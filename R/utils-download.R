# download utilities for educabR
# handles file downloads from INEP

# inep base urls
inep_base_url <- function() {
  "https://download.inep.gov.br"
}

# get file size via HEAD request (returns NULL on failure)
get_remote_file_size <- function(url) {
  tryCatch(
    {
      req <- httr2::request(url) |>
        httr2::req_method("HEAD") |>
        httr2::req_timeout(seconds = 10)

      resp <- httr2::req_perform(req)
      size <- httr2::resp_header(resp, "content-length")

      if (!is.null(size)) as.numeric(size) else NULL
    },
    error = function(e) NULL
  )
}

# verify a downloaded file is structurally plausible
# unlinks destfile and aborts on detected corruption so a bad blob
# is never silently cached
verify_download_integrity <- function(
  destfile,
  expected_size = NULL,
  url = NULL
) {
  if (!file.exists(destfile)) {
    cli::cli_abort("download missing: {.path {destfile}}")
  }

  actual_size <- file.size(destfile)

  if (is.na(actual_size) || actual_size == 0) {
    unlink(destfile)
    cli::cli_abort(c(
      "downloaded file is empty",
      "i" = "retry the download \u2014 the cached file has been deleted"
    ))
  }

  # size check (catches truncation when Content-Length is known)
  if (!is.null(expected_size) && expected_size > 0) {
    diff_pct <- abs(actual_size - expected_size) / expected_size
    if (diff_pct > 0.01) {
      unlink(destfile)
      cli::cli_abort(c(
        "downloaded file looks truncated",
        "x" = "expected {.val {expected_size}} bytes, got {.val {actual_size}}",
        "i" = "retry the download \u2014 the cached file has been deleted"
      ))
    }
  }

  # read first 64 bytes for content sniffing
  first_bytes <- readBin(destfile, "raw", n = 64)

  # HTML masquerade check (server returned an error page with HTTP 200)
  # binary files commonly have NUL bytes in their headers; HTML does not.
  # useBytes = TRUE keeps grepl from trying to interpret arbitrary binary
  # payloads as the system locale and emitting translation warnings
  if (!any(first_bytes == as.raw(0))) {
    first_text <- rawToChar(first_bytes)
    if (
      grepl(
        "^\\s*<(!doctype|html)",
        first_text,
        ignore.case = TRUE,
        useBytes = TRUE
      )
    ) {
      unlink(destfile)
      cli::cli_abort(c(
        "downloaded file is HTML, not data",
        "x" = "server may be in maintenance or returned an error page",
        "i" = if (!is.null(url)) "url: {.url {url}}" else "",
        "i" = "retry the download \u2014 the cached file has been deleted"
      ))
    }
  }

  # archive check (only for files we expect to be an archive): any known
  # archive signature is accepted, because INEP sometimes serves one format
  # under another extension (IDD 2022 is a RAR file named .zip)
  if (tolower(tools::file_ext(destfile)) %in% c("zip", "7z", "rar")) {
    if (is.na(archive_format(first_bytes))) {
      unlink(destfile)
      cli::cli_abort(c(
        "downloaded file is not a valid archive",
        "x" = "no ZIP, 7z or RAR signature in the first bytes",
        "i" = "retry the download \u2014 the cached file has been deleted"
      ))
    }
  }

  invisible(destfile)
}

#' Download a file from INEP
#'
#' @description
#' Internal function to download files from INEP's servers with
#' progress indication and error handling.
#'
#' @param url The URL to download from.
#' @param destfile The destination file path.
#' @param quiet Logical. If `TRUE`, suppresses progress messages.
#'
#' @return The path to the downloaded file.
#'
#' @keywords internal
download_inep_file <- function(url, destfile, quiet = FALSE) {
  # create directory if needed
  dir.create(dirname(destfile), recursive = TRUE, showWarnings = FALSE)

  # query expected size once — reused for the progress message and for the
  # post-download integrity check
  file_size <- get_remote_file_size(url)

  if (!quiet) {
    if (!is.null(file_size)) {
      size_mb <- round(file_size / 1024^2, 1)
      if (size_mb >= 1000) {
        size_label <- paste0(round(size_mb / 1024, 1), " GB")
      } else {
        size_label <- paste0(size_mb, " MB")
      }
      cli::cli_alert_info("downloading {.val {size_label}} from INEP...")
    } else {
      cli::cli_alert_info("downloading from INEP...")
    }
  }

  # timeout is configurable via options(educabR.download_timeout = N) — large
  # microdata files (e.g. ENEM ~1.6 GB) can exceed the 600s default on slow
  # connections
  timeout <- getOption("educabR.download_timeout", default = 600)

  # use httr2 for better error handling
  tryCatch(
    {
      req <- httr2::request(url) |>
        httr2::req_timeout(seconds = timeout) |>
        httr2::req_retry(max_tries = 3, backoff = ~5, retry_on_failure = TRUE)

      resp <- httr2::req_perform(req)

      # write to file
      writeBin(httr2::resp_body_raw(resp), destfile)
    },
    error = function(e) {
      cli::cli_abort(
        c(
          "download failed",
          "x" = "url: {.url {url}}",
          "i" = "error: {conditionMessage(e)}"
        )
      )
    }
  )

  # verify integrity before declaring success; aborts here surface to the
  # user directly instead of being wrapped as "download failed"
  verify_download_integrity(destfile, expected_size = file_size, url = url)

  if (!quiet) {
    size_mb <- round(file.size(destfile) / 1024^2, 2)
    cli::cli_alert_success("downloaded {.val {size_mb}} MB")
  }

  destfile
}

#' Extract a ZIP file
#'
#' @description
#' Internal function to extract ZIP files with progress indication.
#'
#' `utils::unzip()` is tried first. Its zlib backend cannot decode some
#' entries INEP ships (Deflate64 compression, used for `RESULTADOS_2025.csv`
#' in the ENEM 2025 archive) and skips them with only a "zip file is corrupt"
#' warning, so the number of extracted files is compared with the archive's
#' listing. When anything is missing, the archive is extracted again with an
#' external tool (7-Zip, then PowerShell on Windows or `unzip` elsewhere),
#' and an error is raised if the archive is still incomplete.
#'
#' @param zipfile Path to the ZIP file.
#' @param exdir Directory to extract to.
#' @param quiet Logical. If `TRUE`, suppresses progress messages.
#'
#' @return A character vector of extracted file paths.
#'
#' @keywords internal
extract_zip <- function(zipfile, exdir, quiet = FALSE) {
  if (!quiet) {
    cli::cli_alert_info("extracting files...")
  }

  # create directory if needed
  dir.create(exdir, recursive = TRUE, showWarnings = FALSE)

  expected <- zip_file_count(zipfile)

  # utils::unzip warns (instead of failing) on entries it cannot decode:
  # non-ASCII names in old INEP archives and Deflate64 entries. Completeness
  # is checked below by counting, so the warnings themselves are muffled.
  files <- tryCatch(
    suppressWarnings(utils::unzip(zipfile, exdir = exdir)),
    error = function(e) character()
  )

  if (length(files) > 0 && (is.na(expected) || length(files) >= expected)) {
    if (!quiet) {
      cli::cli_alert_success("extracted {.val {length(files)}} file(s)")
    }
    return(files)
  }

  if (!quiet) {
    cli::cli_alert_warning(
      "standard extraction incomplete, trying an external tool..."
    )
  }

  for (tool in zip_external_tools()) {
    ok <- tryCatch(
      {
        tool$run(zipfile, exdir)
        TRUE
      },
      error = function(e) FALSE
    )
    if (!ok) {
      next
    }
    files <- list.files(exdir, recursive = TRUE, full.names = TRUE)
    if (length(files) > 0 && (is.na(expected) || length(files) >= expected)) {
      if (!quiet) {
        cli::cli_alert_success(
          "extracted {.val {length(files)}} file(s) with {tool$name}"
        )
      }
      return(files)
    }
  }

  cli::cli_abort(
    c(
      "could not extract every file from the archive",
      "x" = "file: {.path {zipfile}}",
      "i" = "the archive may use a compression method R cannot read (Deflate64)",
      "i" = "install 7-Zip ({.url https://www.7-zip.org/}) and try again"
    )
  )
}

# number of files (not directories) listed in a ZIP; NA when unreadable
zip_file_count <- function(zipfile) {
  listing <- tryCatch(
    suppressWarnings(utils::unzip(zipfile, list = TRUE)),
    error = function(e) NULL
  )
  if (is.null(listing) || nrow(listing) == 0) {
    return(NA_integer_)
  }
  sum(!grepl("/$", listing$Name))
}

# external extractors, in order of preference; each `run` errors on failure
zip_external_tools <- function() {
  tools <- list()

  sevenz <- find_7z()
  if (nzchar(Sys.which(sevenz)) || file.exists(sevenz)) {
    tools <- c(tools, list(list(
      name = "7-Zip",
      run = function(zipfile, exdir) {
        out <- system2(
          sevenz,
          args = c(
            "x",
            shQuote(normalizePath(zipfile, winslash = "/")),
            paste0(
              "-o",
              shQuote(normalizePath(exdir, winslash = "/", mustWork = FALSE))
            ),
            "-y"
          ),
          stdout = TRUE,
          stderr = TRUE
        )
        status <- attr(out, "status")
        if (!is.null(status) && status != 0) stop("7z exit status ", status)
      }
    )))
  }

  if (.Platform$OS.type == "windows") {
    tools <- c(tools, list(list(
      name = "PowerShell",
      run = function(zipfile, exdir) {
        cmd <- sprintf(
          'powershell -Command "Expand-Archive -Path \'%s\' -DestinationPath \'%s\' -Force"',
          normalizePath(zipfile, winslash = "/"),
          normalizePath(exdir, winslash = "/", mustWork = FALSE)
        )
        status <- system(
          cmd,
          intern = FALSE,
          ignore.stdout = TRUE,
          ignore.stderr = TRUE
        )
        if (status != 0) stop("Expand-Archive exit status ", status)
      }
    )))
  } else if (nzchar(Sys.which("unzip"))) {
    tools <- c(tools, list(list(
      name = "unzip",
      run = function(zipfile, exdir) {
        status <- system2(
          "unzip",
          args = c("-o", "-q", shQuote(zipfile), "-d", shQuote(exdir))
        )
        if (status != 0) stop("unzip exit status ", status)
      }
    )))
  }

  tools
}

# find the 7z executable (checks PATH and common install locations)
find_7z <- function() {
  # try PATH first
  path_result <- Sys.which("7z")
  if (nzchar(path_result)) {
    return(unname(path_result))
  }

  # common install locations on Windows
  if (.Platform$OS.type == "windows") {
    candidates <- c(
      file.path(Sys.getenv("ProgramFiles"), "7-Zip", "7z.exe"),
      file.path(Sys.getenv("ProgramFiles(x86)"), "7-Zip", "7z.exe"),
      "C:/Program Files/7-Zip/7z.exe",
      "C:/Program Files (x86)/7-Zip/7z.exe"
    )
    for (path in candidates) {
      if (file.exists(path)) return(normalizePath(path, winslash = "/"))
    }
  }

  # not found — return "7z" and let system2 produce the error
  "7z"
}

#' Identify an archive format from its first bytes
#'
#' @description
#' Internal function. Returns `"zip"`, `"7z"` or `"rar"` from the file
#' signature, or `NA` when none matches. Used instead of the extension,
#' which INEP does not always get right (IDD 2022 is a RAR named `.zip`).
#'
#' @param bytes A raw vector with the first bytes of the file (at least 6).
#'
#' @return A string or `NA_character_`.
#'
#' @keywords internal
archive_format <- function(bytes) {
  starts <- function(sig) {
    length(bytes) >= length(sig) && identical(bytes[seq_along(sig)], sig)
  }
  if (starts(as.raw(c(0x50, 0x4B, 0x03, 0x04)))) {
    return("zip")
  }
  if (starts(as.raw(c(0x37, 0x7A, 0xBC, 0xAF, 0x27, 0x1C)))) {
    return("7z")
  }
  if (starts(as.raw(c(0x52, 0x61, 0x72, 0x21, 0x1A, 0x07)))) {
    return("rar")
  }
  NA_character_
}

#' Extract an archive file (ZIP, 7z, or RAR)
#'
#' @description
#' Internal function to extract archive files. Supports ZIP, 7z, and RAR
#' formats. For ZIP files, delegates to [extract_zip()]. For 7z and RAR
#' files, uses the system `7z` command.
#'
#' @param archive Path to the archive file.
#' @param exdir Directory to extract to.
#' @param quiet Logical. If `TRUE`, suppresses progress messages.
#'
#' @return A character vector of extracted file paths.
#'
#' @keywords internal
extract_archive <- function(archive, exdir, quiet = FALSE) {
  # dispatch on the file's signature, falling back to the extension
  ext <- if (file.exists(archive)) {
    archive_format(readBin(archive, "raw", n = 8L))
  } else {
    NA_character_
  }
  if (is.na(ext)) {
    ext <- tools::file_ext(archive)
  }

  if (tolower(ext) == "zip") {
    return(extract_zip(archive, exdir, quiet = quiet))
  }

  if (tolower(ext) %in% c("7z", "rar")) {
    if (!quiet) {
      cli::cli_alert_info("extracting {.val {ext}} archive...")
    }

    dir.create(exdir, recursive = TRUE, showWarnings = FALSE)

    # 7z handles both .7z and .rar formats
    sevenz_cmd <- find_7z()

    result <- tryCatch(
      {
        system2(
          sevenz_cmd,
          args = c(
            "x",
            shQuote(normalizePath(archive, winslash = "/")),
            paste0(
              "-o",
              shQuote(normalizePath(exdir, winslash = "/", mustWork = FALSE))
            ),
            "-y"
          ),
          stdout = TRUE,
          stderr = TRUE
        )
      },
      error = function(e) {
        cli::cli_abort(
          c(
            "failed to extract {.val {ext}} archive",
            "x" = "file: {.path {archive}}",
            "i" = "install 7-Zip ({.url https://www.7-zip.org/}) and ensure {.code 7z} is in PATH",
            "i" = "error: {conditionMessage(e)}"
          )
        )
      }
    )

    files <- list.files(exdir, recursive = TRUE, full.names = TRUE)

    if (length(files) == 0) {
      cli::cli_abort(
        c(
          "no files extracted from {.val {ext}} archive",
          "x" = "file: {.path {archive}}"
        )
      )
    }

    if (!quiet) {
      cli::cli_alert_success("extracted {.val {length(files)}} file(s)")
    }

    return(files)
  }

  cli::cli_abort("unsupported archive format: {.val {ext}}")
}

#' Build INEP microdata URL
#'
#' @description
#' Internal function to construct URLs for INEP microdata.
#'
#' @param dataset The dataset name (e.g., "censo_escolar", "enem").
#' @param year The year of the data.
#' @param ... Additional parameters for URL construction.
#'
#' @return A character string with the URL.
#'
#' @keywords internal
build_inep_url <- function(dataset, year, ...) {
  base <- inep_base_url()

  url <- switch(
    dataset,
    "censo_escolar" = {
      # 2025: INEP added trailing underscore to filename
      suffix <- if (year == 2025) "_" else ""
      str_c(
        base,
        "/dados_abertos/microdados_censo_escolar_",
        year,
        suffix,
        ".zip"
      )
    },
    "enem" = str_c(
      base,
      "/microdados/microdados_enem_",
      year,
      ".zip"
    ),
    "saeb" = {
      level <- list(...)$level %||% "fundamental_medio"
      if (year == 2021) {
        level_suffix <- switch(
          level,
          "fundamental_medio" = "_ensino_fundamental_e_medio",
          "educacao_infantil" = "_educacao_infantil"
        )
        str_c(base, "/microdados/microdados_saeb_", year, level_suffix, ".zip")
      } else {
        str_c(base, "/microdados/microdados_saeb_", year, ".zip")
      }
    },
    "censo_superior" = str_c(
      base,
      "/microdados/microdados_censo_da_educacao_superior_",
      year,
      ".zip"
    ),
    "enade" = str_c(
      base,
      "/microdados/microdados_enade_",
      year,
      ".zip"
    ),
    "encceja" = str_c(
      base,
      "/microdados/microdados_encceja_",
      year,
      ".zip"
    ),
    "enem_escola" = str_c(
      base,
      "/microdados/enem_por_escola/2005_a_2015/microdados_enem_por_escola.zip"
    ),
    "idd" = {
      ext <- if (year >= 2021) ".zip" else ".7z"
      str_c(base, "/microdados/microdados_IDD_", year, ext)
    },
    "ideb" = {
      # ideb has different structure, handled separately
      str_c(base, "/ideb/", year, "/")
    },
    cli::cli_abort("unknown dataset: {.val {dataset}}")
  )

  url
}

# hardcoded fallback years (used when dynamic discovery fails)
fallback_years <- function(dataset) {
  switch(
    dataset,
    "censo_escolar" = 1995:2025,
    "enem" = 1998:2025,
    "saeb" = c(2011L, 2013L, 2015L, 2017L, 2019L, 2021L, 2023L, 2025L),
    "censo_superior" = 2009:2024,
    "enade" = c(2004L:2019L, 2021L:2023L),
    # INEP published no ENCCEJA microdata for 2015, 2016 and 2021 (404)
    "encceja" = c(2014L, 2017L:2020L, 2022L:2025L),
    "idd" = c(2014L:2019L, 2021L:2023L),
    "cpc" = c(2007L:2019L, 2021L:2023L),
    "conceito_enade" = c(2004L:2019L, 2021L:2023L, 2025L),
    "igc" = c(2007L:2019L, 2021L:2023L),
    "capes" = 2013:2024,
    "ideb" = c(2017L, 2019L, 2021L, 2023L, 2025L),
    "fundeb" = as.integer(names(fundeb_recursos_ids)),
    "fundeb_enrollment" = 2017:2018
  )
}

# candidate year range for HEAD-check discovery
# returns NULL for datasets that don't use HEAD discovery
candidate_year_range <- function(dataset) {
  current_year <- as.integer(format(Sys.Date(), "%Y"))
  switch(
    dataset,
    "censo_escolar" = 1995:current_year,
    "enem" = 1998:current_year,
    "saeb" = seq(2011L, current_year, by = 2L),
    "censo_superior" = 2009:current_year,
    "encceja" = setdiff(2014:current_year, c(2015L, 2016L, 2021L)),
    "idd" = setdiff(2014:current_year, 2020L),
    NULL
  )
}

# HEAD-check a URL; FALSE on any error or status >= 400
inep_head_ok <- function(url) {
  tryCatch(
    {
      req <- httr2::request(url) |>
        httr2::req_method("HEAD") |>
        httr2::req_timeout(seconds = 5) |>
        httr2::req_error(is_error = function(resp) FALSE)
      resp <- httr2::req_perform(req)
      httr2::resp_status(resp) < 400
    },
    error = function(e) FALSE
  )
}

# discover available years via HEAD requests to INEP URLs
# only probes candidates beyond the known list; known years are never
# removed — a transient HEAD failure must not hide a valid year (#17)
discover_inep_years <- function(dataset) {
  candidates <- candidate_year_range(dataset)
  if (is.null(candidates)) {
    return(NULL)
  }

  known <- fallback_years(dataset)
  new_candidates <- sort(candidates[candidates > max(known)])

  if (length(new_candidates) == 0) {
    return(known)
  }

  check_results <- vapply(
    new_candidates,
    function(year) {
      url <- tryCatch(
        build_inep_url(dataset, year),
        error = function(e) NA_character_
      )
      if (is.na(url)) {
        return(FALSE)
      }

      inep_head_ok(url)
    },
    logical(1)
  )

  sort(unique(c(known, new_candidates[check_results])))
}

# discover available years for FUNDEB enrollment via OData API
# checks ALL candidate years (API data can change unpredictably)
discover_fundeb_enrollment_years <- function() {
  current_year <- as.integer(format(Sys.Date(), "%Y"))
  to_check <- 2007L:current_year

  base_url <- fundeb_enrollment_api_url()

  check_results <- vapply(
    to_check,
    function(year) {
      tryCatch(
        {
          req <- httr2::request(base_url) |>
            httr2::req_url_query(
              `$filter` = paste0("AnoCenso eq ", year),
              `$top` = 1,
              `$format` = "json"
            ) |>
            httr2::req_timeout(seconds = 10) |>
            httr2::req_error(is_error = function(resp) FALSE)
          resp <- httr2::req_perform(req)
          body <- httr2::resp_body_json(resp)
          length(body$value) > 0
        },
        error = function(e) FALSE
      )
    },
    logical(1)
  )

  sort(to_check[check_results])
}

# discover available years for ENADE (inconsistent URLs, needs map + pattern tries)
# only probes candidates beyond the known list; known years are never
# removed — a transient HEAD failure must not hide a valid year (#17)
discover_enade_years <- function() {
  current_year <- as.integer(format(Sys.Date(), "%Y"))
  known_years <- sort(as.integer(names(enade_urls)))
  max_known <- max(known_years)

  if (max_known >= current_year) {
    return(known_years)
  }

  new_candidates <- setdiff((max_known + 1L):current_year, 2020L)

  base <- inep_base_url()

  check_results <- vapply(
    new_candidates,
    function(year) {
      # new years aren't in the URL map, try multiple patterns
      urls <- c(
        str_c(base, "/microdados/microdados_enade_", year, ".zip"),
        str_c(base, "/microdados/microdados_enade_", year, "_LGPD.zip"),
        str_c(base, "/microdados/microdados_enade_", year, "_LGPD.rar")
      )

      for (url in urls) {
        if (inep_head_ok(url)) return(TRUE)
      }
      FALSE
    },
    logical(1)
  )

  sort(unique(c(known_years, new_candidates[check_results])))
}

# main discovery dispatcher
discover_available_years <- function(dataset) {
  # datasets with HEAD-checkable INEP URLs (consistent patterns)
  head_check <- c(
    "censo_escolar",
    "enem",
    "saeb",
    "censo_superior",
    "encceja",
    "idd"
  )

  if (dataset %in% head_check) {
    return(discover_inep_years(dataset))
  }

  # ENADE: inconsistent URLs, needs special handling
  if (dataset == "enade") {
    return(discover_enade_years())
  }

  # datasets with hardcoded URL maps (years = map keys)
  if (dataset == "conceito_enade") {
    # own spreadsheets + 2007-2011 from the Enade/CPC table + 2025
    return(sort(unique(c(
      as.integer(names(conceito_enade_urls)),
      2007L:2011L,
      2025L
    ))))
  }
  if (dataset == "cpc") {
    return(sort(as.integer(names(cpc_urls))))
  }
  if (dataset == "igc") {
    return(sort(as.integer(names(igc_urls))))
  }
  if (dataset == "fundeb") {
    return(sort(as.integer(names(fundeb_recursos_ids))))
  }

  # FUNDEB enrollment: query OData API
  if (dataset == "fundeb_enrollment") {
    return(discover_fundeb_enrollment_years())
  }

  # capes, ideb: discovery not practical, use fallback
  NULL
}

#' Check available years for a dataset
#'
#' @description
#' Returns the years available for a given dataset. On the first call in a
#' session, queries the data source to discover which years are actually
#' available (requires internet). Results are cached for the session.
#' Falls back to a known list if discovery fails.
#'
#' @param dataset The dataset name.
#'
#' @return An integer vector of available years.
#'
#' @export
#'
#' @examples
#' \dontrun{
#' available_years("enem")
#' available_years("enade")
#' available_years("fundeb_enrollment")
#' }
available_years <- function(dataset) {
  dataset <- match.arg(
    dataset,
    choices = c(
      "censo_escolar",
      "enem",
      "saeb",
      "censo_superior",
      "enade",
      "encceja",
      "idd",
      "cpc",
      "conceito_enade",
      "igc",
      "capes",
      "ideb",
      "fundeb",
      "fundeb_enrollment"
    )
  )

  # check session cache

  cache_key <- paste0("available_years_", dataset)
  cached <- .educabr_env[[cache_key]]
  if (!is.null(cached)) {
    return(cached)
  }

  # skip discovery if disabled (e.g., during testing)
  skip_discovery <- identical(Sys.getenv("EDUCABR_SKIP_DISCOVERY"), "true")

  # try dynamic discovery
  years <- if (skip_discovery) {
    NULL
  } else {
    tryCatch(
      discover_available_years(dataset),
      error = function(e) NULL
    )
  }

  # fallback to hardcoded list if discovery fails
  if (is.null(years) || length(years) == 0) {
    years <- fallback_years(dataset)
  }

  # cache for the session
  .educabr_env[[cache_key]] <- years

  years
}

#' Validate year parameter
#'
#' @description
#' Internal function to validate that a year is available for a dataset.
#'
#' @param year The year to validate.
#' @param dataset The dataset name.
#'
#' @return The validated year (invisibly), or aborts with error.
#'
#' @keywords internal
validate_year <- function(year, dataset) {
  if (length(year) != 1L || !is.numeric(year)) {
    cli::cli_abort(
      c(
        "{.arg year} must be a single number",
        "x" = "got {.cls {class(year)}} of length {length(year)}",
        "i" = "this function downloads one year per call",
        "i" = "to combine years, use {.code purrr::map_dfr(years, \\(y) get_xxx(y))}"
      )
    )
  }

  available <- available_years(dataset)

  if (!year %in% available) {
    cli::cli_abort(
      c(
        "year {.val {year}} not available for {.val {dataset}}",
        "i" = "available years: {.val {available}}"
      )
    )
  }

  invisible(year)
}

#' Find data files in extracted directory
#'
#' @description
#' Internal function to locate the main data files after extraction.
#'
#' @param exdir The extraction directory.
#' @param pattern Optional regex pattern to filter files.
#'
#' @return A character vector of file paths.
#'
#' @keywords internal
find_data_files <- function(exdir, pattern = "\\.(csv|CSV|txt|TXT)$") {
  files <- list.files(
    exdir,
    pattern = pattern,
    recursive = TRUE,
    full.names = TRUE
  )

  if (length(files) == 0) {
    cli::cli_abort(
      c(
        "no data files found",
        "i" = "directory: {.path {exdir}}",
        "i" = "pattern: {.val {pattern}}"
      )
    )
  }

  files
}

#' Detect file delimiter
#'
#' @description
#' Internal function to detect the delimiter used in a CSV file by reading
#' the first line and counting occurrences of common delimiters.
#'
#' @param file Path to the data file.
#'
#' @return The detected delimiter character.
#'
#' @keywords internal
detect_delim <- function(file) {
  first_line <- readLines(file, n = 1, warn = FALSE)

  counts <- c(
    ";" = str_count(first_line, ";"),
    "|" = str_count(first_line, "\\|"),
    "," = str_count(first_line, ","),
    "\t" = str_count(first_line, "\t")
  )

  names(which.max(counts))
}

#' Detect file encoding
#'
#' @description
#' Internal function to detect the encoding of a text file.
#' INEP files typically use Latin-1 or UTF-8.
#'
#' @param file Path to the file.
#'
#' @return A character string with the encoding name.
#'
#' @keywords internal
detect_encoding <- function(file, chunk_size = 4 * 1024^2) {
  # Decide on the first chunk that holds a non-ASCII byte. A fixed sample
  # of the first bytes is not enough: in Censo Escolar 2000 (latin1) the
  # first accent is 238 MB into a 318 MB file, so a 10 KB sample said
  # "UTF-8" and 34,882 values of `uf` came out as "S�o Paulo".
  # A file with no non-ASCII byte at all reads the same either way.
  # validUTF8() behaves the same on every platform; the former
  # iconv(from = "UTF-8", to = "UTF-8") check returned NA for invalid
  # bytes on Windows and Linux but not on macOS.
  con <- file(file, "rb")
  on.exit(close(con), add = TRUE)
  carry <- raw(0)

  repeat {
    bytes <- readBin(con, "raw", n = chunk_size)
    if (length(bytes) == 0L) {
      return("UTF-8")
    }
    bytes <- c(carry, bytes)
    carry <- raw(0)
    if (!any(bytes > as.raw(0x7F))) {
      next
    }
    # a chunk that stops before the end of the file may cut a multibyte
    # character: keep the incomplete tail for the next chunk
    full <- length(bytes) >= chunk_size
    if (full) {
      kept <- drop_incomplete_utf8_tail(bytes)
      carry <- bytes[seq_along(bytes) > length(kept)]
      bytes <- kept
    }
    bytes <- bytes[bytes != as.raw(0)]
    return(utf8_or_latin1(rawToChar(bytes)))
  }
}

#' Decide between UTF-8 and latin1 for a chunk of text
#'
#' @description
#' Internal function. A chunk that is valid UTF-8 is UTF-8. One that is
#' not is judged line by line, among the lines that hold a non-ASCII
#' byte: latin1 text almost never forms a valid UTF-8 line, so when most
#' of those lines are valid the file is UTF-8 with a few cells damaged at
#' the source. SAEB 2025 `TS_DIRETOR.csv` is UTF-8 with 3,849 damaged
#' cells out of 39,538; calling it latin1 on the first invalid byte
#' turned the other 35,689 into mojibake. Read as UTF-8, the invalid
#' bytes of the damaged cells come out as U+FFFD.
#'
#' @param text A string of unknown encoding with at least one non-ASCII
#'   byte.
#'
#' @return `"UTF-8"` or `"latin1"`.
#'
#' @keywords internal
utf8_or_latin1 <- function(text) {
  if (validUTF8(text)) {
    return("UTF-8")
  }
  lines <- strsplit(text, "\n", fixed = TRUE, useBytes = TRUE)[[1]]
  # an ASCII line is the same in both encodings and says nothing
  high <- vapply(
    lines,
    function(line) any(charToRaw(line) > as.raw(0x7F)),
    logical(1),
    USE.NAMES = FALSE
  )
  if (mean(validUTF8(lines[high])) > 0.5) "UTF-8" else "latin1"
}

#' Drop an incomplete UTF-8 sequence at the end of a raw vector
#'
#' @description
#' Internal function. A fixed-size chunk read from a UTF-8 file can cut a
#' multibyte character. Only a trailing lead byte whose sequence is
#' incomplete (with its continuation bytes) is dropped, so a latin1 byte
#' at the end is kept and still makes the chunk invalid.
#'
#' @param bytes A raw vector.
#'
#' @return The raw vector, possibly shorter.
#'
#' @keywords internal
drop_incomplete_utf8_tail <- function(bytes) {
  n <- length(bytes)
  for (i in rev(seq_len(n))[seq_len(min(4L, n))]) {
    b <- as.integer(bytes[i])
    if (b < 0x80) {
      return(bytes)
    }
    if (b >= 0xC0) {
      expected <- if (b >= 0xF0) {
        4L
      } else if (b >= 0xE0) {
        3L
      } else {
        2L
      }
      if (n - i + 1L < expected) {
        return(bytes[seq_len(i - 1L)])
      }
      return(bytes)
    }
  }
  bytes
}

#' Fold text to ASCII the same way on every platform
#'
#' @description
#' Internal function used to build column names and to compare sheet
#' names. `iconv(to = "ASCII//TRANSLIT")` is platform-dependent: macOS
#' turns "i-acute" into "'i", so names such as "Municipio" (with accent)
#' came out as `munic_ipio` there. This uses ICU's Latin-ASCII transform
#' and then reproduces the names educabR already produced on Windows:
#' ordinal indicators become letters ("N.o" -> "no"), superscript digits
#' become digits, and Greek letters and sharp s are dropped.
#'
#' @param x A character vector.
#'
#' @return A character vector.
#'
#' @keywords internal
ascii_fold <- function(x) {
  # code points keep this file ASCII-only:
  # 00BA/00AA ordinal o/a, 00B9/00B2/00B3 superscript 1/2/3, 00DF sharp s
  from <- intToUtf8(c(0xBA, 0xAA, 0xB9, 0xB2, 0xB3))
  x <- chartr(from, "oa123", x)
  x <- stringi::stri_replace_all_regex(
    x,
    str_c("[\\p{Greek}", intToUtf8(0xDF), "]"),
    " "
  )
  stringi::stri_trans_general(x, "Latin-ASCII")
}

#' Normalize character columns to UTF-8 NFC
#'
#' @description
#' Ensures every character column in a data frame is valid UTF-8 in
#' canonical NFC form. Without this step, equality comparisons against
#' string literals fail silently on Windows when the source file's
#' encoding produces decomposed (NFD) or otherwise non-canonical strings
#' (e.g. `filter(rede == "Pública")` returns 0 rows even though
#' `"Pública"` is in the data). Applied at every read entrypoint —
#' [read_inep_file()], [read_ideb_excel()], [read_excel_safe()], and the
#' FUNDEB OData fetcher — so downstream user code can compare with
#' literals safely on any platform.
#'
#' @param df A data frame.
#'
#' @return The data frame with character columns normalized; non-character
#'   columns are returned unchanged.
#'
#' @keywords internal
normalize_utf8_nfc <- function(df) {
  chr_cols <- vapply(df, is.character, logical(1))
  if (any(chr_cols)) {
    df[chr_cols] <- lapply(df[chr_cols], function(x) {
      stringi::stri_trans_nfc(enc2utf8(x))
    })
  }
  df
}

#' Read INEP data file
#'
#' @description
#' Internal function to read INEP data files with appropriate settings.
#'
#' @param file Path to the data file.
#' @param delim The delimiter character.
#' @param encoding The file encoding.
#' @param n_max Maximum number of rows to read.
#' @param quiet Logical. If `TRUE`, suppresses the large-file advisory.
#'
#' @return A tibble with the data.
#'
#' @keywords internal
read_inep_file <- function(
  file,
  delim = ";",
  encoding = NULL,
  n_max = Inf,
  quiet = FALSE
) {
  # detect encoding if not specified
  if (is.null(encoding)) {
    encoding <- detect_encoding(file)
  }

  cli::cli_alert_info("reading file with encoding: {.val {encoding}}")

  # read header to detect code columns (CO_*, CD_* should be character)
  header <- readr::read_delim(
    file,
    delim = delim,
    locale = readr::locale(encoding = encoding),
    show_col_types = FALSE,
    n_max = 0
  )

  col_names <- names(header)
  is_code <- grepl("^(CO_|CD_)", col_names, ignore.case = TRUE)

  col_spec <- NULL
  if (any(is_code)) {
    col_spec <- readr::cols(.default = readr::col_guess())
    for (name in col_names[is_code]) {
      col_spec$cols[[name]] <- readr::col_character()
    }
  }

  # advise when reading a large file in full (issue #5) — recent Censo
  # Escolar microdata reaches ~50M rows and silently exhausts memory
  if (!quiet && is.infinite(n_max) && file.size(file) > 500 * 1024^2) {
    size_gb <- round(file.size(file) / 1024^3, 1)
    cli::cli_alert_warning(c(
      "lendo arquivo grande ({size_gb} GB) inteiramente em memoria",
      "i" = "considere {.arg n_max} ou filtros por UF para reduzir"
    ))
  }

  # read with readr; its "parsing issues" warning is muffled because the
  # columns with problems are re-read just below
  df <- withCallingHandlers(
    readr::read_delim(
      file,
      delim = delim,
      locale = readr::locale(encoding = encoding),
      show_col_types = FALSE,
      n_max = n_max,
      col_types = col_spec,
      progress = TRUE
    ),
    warning = function(w) {
      if (grepl("parsing issues", conditionMessage(w), fixed = TRUE)) {
        invokeRestart("muffleWarning")
      }
    }
  )

  df <- reread_problem_columns(df, file, delim, encoding, n_max)

  normalize_utf8_nfc(df)
}

#' Re-read columns that readr failed to parse
#'
#' @description
#' Internal helper for [read_inep_file()]. readr guesses each column type
#' from the first 1,000 rows; a column that is empty there is read as
#' logical and every later value becomes `NA` (Censo Escolar 1995: 234
#' values of `VEM2206`, 1997: 567 of `VPE626`). Columns with parsing
#' problems are read again as text and their type is guessed from all
#' values. Columns without problems are untouched.
#'
#' @param df The tibble returned by `readr::read_delim()`.
#' @param file,delim,encoding,n_max The arguments of that read.
#'
#' @return The tibble with those columns replaced.
#'
#' @keywords internal
reread_problem_columns <- function(df, file, delim, encoding, n_max = Inf) {
  probs <- readr::problems(df)
  bad <- if (nrow(probs) > 0L) {
    unique(names(df)[unique(probs$col)])
  } else {
    character()
  }

  # INEP files have no true logical columns: readr reads answer letters
  # "T"/"F" as TRUE/FALSE (SAEB 2021 diretor: 17,427 answers "F" became
  # FALSE). Those columns are re-read and kept as text.
  as_text <- names(df)[vapply(
    df,
    function(x) is.logical(x) && any(!is.na(x)),
    logical(1)
  )]

  bad <- unique(c(bad, as_text))
  bad <- bad[!is.na(bad) & nzchar(bad)]
  if (length(bad) == 0L) {
    return(df)
  }

  fixed <- readr::read_delim(
    file,
    delim = delim,
    locale = readr::locale(encoding = encoding),
    col_select = dplyr::all_of(bad),
    col_types = readr::cols(.default = readr::col_character()),
    n_max = n_max,
    show_col_types = FALSE,
    progress = FALSE
  )
  # columns guessed logical: numbers ("0" counts in Censo Escolar 1995-2006,
  # read as FALSE) become numeric, letters ("F" answers) stay text
  for (col in as_text) {
    x <- fixed[[col]]
    if (all(grepl("^-?[0-9]+([.][0-9]+)?$", trimws(x[!is.na(x)])))) {
      fixed[[col]] <- as.numeric(x)
    }
  }

  to_type <- setdiff(bad, as_text)
  if (length(to_type) > 0L) {
    text <- fixed
    # no `encoding` here: `fixed` is already UTF-8, and converting it from
    # latin1 a second time turned "N\u00e3o" into "N\u00c3\u00a3o" (SAEB
    # 2025 professor, 30 answers of `Q002`)
    fixed[to_type] <- readr::type_convert(
      fixed[to_type],
      col_types = readr::cols(.default = readr::col_guess()),
      guess_integer = FALSE
    )
    # a column guessed logical again from all values holds letters: text
    relogical <- to_type[vapply(fixed[to_type], is.logical, logical(1))]
    for (col in relogical) {
      fixed[[col]] <- text[[col]]
    }
  }

  for (col in bad) {
    df[[col]] <- fixed[[col]]
  }
  df
}
