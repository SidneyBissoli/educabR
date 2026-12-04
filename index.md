# educabR

🇧🇷 [Leia em
Português](https://github.com/SidneyBissoli/educabR/blob/main/README.pt-BR.md)

**educabR** gives you direct access to Brazil’s main public education
datasets — from school census and national exams to university
indicators and education funding — all from within R. No manual
downloads, no navigating government portals: just pick a dataset, choose
the year, and get a clean, analysis-ready table.

The package covers 14 datasets published by INEP, FNDE, CAPES, and STN,
spanning basic education, higher education, graduate programs, and
FUNDEB funding.

> **Independent project.** educabR is not affiliated with or endorsed by
> INEP, FNDE, CAPES or the National Treasury (STN). The data belongs to
> those agencies, downloaded from their official portals as published.

## Questions it answers

- *“Which R package downloads ENEM, SAEB and School Census microdata
  from INEP?”* —
  [`get_enem()`](https://sidneybissoli.github.io/educabR/reference/get_enem.md),
  [`get_saeb()`](https://sidneybissoli.github.io/educabR/reference/get_saeb.md),
  [`get_censo_escolar()`](https://sidneybissoli.github.io/educabR/reference/get_censo_escolar.md);
  ENEM goes back to 1998 and the School Census to 1995.
- *“How do I get IDEB results by municipality and by school?”* —
  [`get_ideb()`](https://sidneybissoli.github.io/educabR/reference/get_ideb.md)
  (`level = "municipio"` or `"escola"`) and
  [`get_ideb_series()`](https://sidneybissoli.github.io/educabR/reference/get_ideb_series.md)
  for the historical series.
- *“What is there for the Higher Education Census and ENADE in R?”* —
  [`get_censo_superior()`](https://sidneybissoli.github.io/educabR/reference/get_censo_superior.md),
  [`get_enade()`](https://sidneybissoli.github.io/educabR/reference/get_enade.md),
  plus the quality indicators
  [`get_conceito_enade()`](https://sidneybissoli.github.io/educabR/reference/get_conceito_enade.md),
  [`get_cpc()`](https://sidneybissoli.github.io/educabR/reference/get_cpc.md),
  [`get_idd()`](https://sidneybissoli.github.io/educabR/reference/get_idd.md)
  and
  [`get_igc()`](https://sidneybissoli.github.io/educabR/reference/get_igc.md).
- *“How much FUNDEB money went to each state?”* —
  [`get_fundeb_distribution()`](https://sidneybissoli.github.io/educabR/reference/get_fundeb_distribution.md)
  and
  [`get_fundeb_enrollment()`](https://sidneybissoli.github.io/educabR/reference/get_fundeb_enrollment.md).
- *“Which graduate programmes does CAPES evaluate, and how?”* —
  [`get_capes()`](https://sidneybissoli.github.io/educabR/reference/get_capes.md).
- *“Which editions exist for a dataset before I download anything?”* —
  [`available_years()`](https://sidneybissoli.github.io/educabR/reference/available_years.md),
  [`list_censo_files()`](https://sidneybissoli.github.io/educabR/reference/list_censo_files.md),
  [`list_ideb_available()`](https://sidneybissoli.github.io/educabR/reference/list_ideb_available.md).

Data comes straight from the agencies at call time: no account, no API
key, no cloud project. Column names, categorical values and free text
stay in Portuguese, exactly as the agency publishes them.

## How it compares

Base dos Dados and `microdadosBrasil` are the usual answers to
“Brazilian education data in R”, and `educabR` replaces neither — the
three sit in different places. The full comparison, with coverage per
dataset and a measured example, is in [**educabR and the
alternatives**](https://sidneybissoli.github.io/educabR/articles/educabr-and-the-alternatives.html).
The short version:

|  | what it is | when to prefer it |
|----|----|----|
| **educabR** (CRAN) | Downloads and parses what INEP, FNDE, CAPES and STN publish; returns tibbles | The question is about education, in R, and you would rather not set up anything |
| [basedosdados](https://CRAN.R-project.org/package=basedosdados) (CRAN) | R client for Base dos Dados’ curated lake, queried over BigQuery | The question crosses domains and you have a Google Cloud project |
| [microdadosBrasil](https://github.com/lucasmation/microdadosBrasil) (GitHub) | Reads classic microdata files; INEP coverage ends in 2014, last commit 2019 | You need the pre-2015 files it already maps — notably the Higher Education Census before 2009 |

## Quick example

Map IDEB scores across Brazilian states with just a few lines:

\
`# install package "pacman" if it is not installed`\
`if`` ``(``!`[`require`](https://rdrr.io/r/base/library.html)`(`[`"pacman"`](https://github.com/trinker/pacman)`)``)`` `[`install.packages`](https://rdrr.io/r/utils/install.packages.html)`(``"pacman"``)`\
\
`# install and/or load packages`\
`p_load``(`\
`  ``educabR``,`\
`  ``geobr``,`\
`  ``tidyverse`\
`)`\
\
`# read ideb data`\
`ideb`` ``<-`` `[`get_ideb`](https://sidneybissoli.github.io/educabR/reference/get_ideb.md)`(`\
`  level  ``=`` ``"estado"``, `\
`  stage  ``=`` ``"anos_iniciais"``, `\
`  metric ``=`` ``"indicador"``, `\
`  year   ``=`` ``2023`\
`  ``)`\
\
`# read spatial data`\
`states`` ``<-`` ``read_state``(``year ``=`` ``2020``, showProgress ``=`` ``FALSE``)`\
\
`# plot data`\
`states`` ``|>`\
`  ``left_join``(``ideb``, by ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"abbrev_state"`` ``=`` ``"uf_sigla"``)``)`` ``|>`\
`  ``drop_na``(``)`` ``|>`\
`  `[`filter`](https://rdrr.io/r/stats/filter.html)`(``rede`` ``==`` ``"Pública"`` ``&`` ``indicador`` ``==`` ``"IDEB"``)`` ``|>`\
`  ``ggplot``(``)`` ``+`\
`  ``geom_sf``(``aes``(``fill ``=`` ``valor``)``, color ``=`` ``"white"``, size ``=`` ``.2``)`` ``+`\
`  ``scale_fill_distiller``(``palette ``=`` ``"YlGn"``, direction ``=`` ``1``, name ``=`` ``"IDEB"``)`` ``+`\
`  ``labs``(`\
`    title    ``=`` ``"IDEB - public school system - 2023"``,`\
`    subtitle ``=`` ``"Early elementary (1º - 4º) by state"`\
`  ``)`` ``+`\
`  ``theme_void``(``)`

![](reference/figures/README-quick-example.png)

## Installation

Install from CRAN:

\
[`install.packages`](https://rdrr.io/r/utils/install.packages.html)`(``"educabR"``)`

Or install the development version from GitHub:

\
`# install.packages("remotes")`\
`remotes``::`[`install_github`](https://remotes.r-lib.org/reference/install_github.html)`(``"SidneyBissoli/educabR"``)`

## Features

### Basic Education

| Dataset | Function | Available Years |
|----|----|----|
| IDEB - Basic Education Development Index | [`get_ideb()`](https://sidneybissoli.github.io/educabR/reference/get_ideb.md), [`get_ideb_series()`](https://sidneybissoli.github.io/educabR/reference/get_ideb_series.md) | 2017, 2019, 2021, 2023, 2025 |
| ENEM - National High School Exam | [`get_enem()`](https://sidneybissoli.github.io/educabR/reference/get_enem.md), [`get_enem_itens()`](https://sidneybissoli.github.io/educabR/reference/get_enem_itens.md) | 1998-2025 |
| School Census | [`get_censo_escolar()`](https://sidneybissoli.github.io/educabR/reference/get_censo_escolar.md) | 1995-2024 |
| SAEB - Basic Education Assessment System | [`get_saeb()`](https://sidneybissoli.github.io/educabR/reference/get_saeb.md) | 2011-2023 (biennial) |
| ENCCEJA - Youth and Adult Certification Exam | [`get_encceja()`](https://sidneybissoli.github.io/educabR/reference/get_encceja.md) | 2014, 2017-2020, 2022-2025 |
| ENEM by School (discontinued) | [`get_enem_escola()`](https://sidneybissoli.github.io/educabR/reference/get_enem_escola.md) | 2005-2015 |

### Higher Education

| Dataset | Function | Available Years |
|----|----|----|
| Higher Education Census | [`get_censo_superior()`](https://sidneybissoli.github.io/educabR/reference/get_censo_superior.md) | 2009-2024 |
| ENADE - National Student Performance Exam | [`get_enade()`](https://sidneybissoli.github.io/educabR/reference/get_enade.md) | 2004-2019, 2021-2023 |
| Conceito Enade - course-level ENADE indicator | [`get_conceito_enade()`](https://sidneybissoli.github.io/educabR/reference/get_conceito_enade.md) | 2004-2019, 2021-2023, 2025 |
| IDD - Value-Added Indicator | [`get_idd()`](https://sidneybissoli.github.io/educabR/reference/get_idd.md) | 2014-2023 |
| CPC - Preliminary Course Concept | [`get_cpc()`](https://sidneybissoli.github.io/educabR/reference/get_cpc.md) | 2007-2023 |
| IGC - General Courses Index | [`get_igc()`](https://sidneybissoli.github.io/educabR/reference/get_igc.md) | 2007-2023 |

### Graduate Education

| Dataset | Function | Available Years |
|----|----|----|
| CAPES - Graduate programs, students, faculty | [`get_capes()`](https://sidneybissoli.github.io/educabR/reference/get_capes.md) | 2013-2024 |

### Education Funding

| Dataset | Function | Available Years |
|----|----|----|
| FUNDEB - Resource distribution | [`get_fundeb_distribution()`](https://sidneybissoli.github.io/educabR/reference/get_fundeb_distribution.md) | 2007-2026 |
| FUNDEB - Enrollment counts | [`get_fundeb_enrollment()`](https://sidneybissoli.github.io/educabR/reference/get_fundeb_enrollment.md) | 2007-2026 |

## Examples

### IDEB

\
[`library`](https://rdrr.io/r/base/library.html)`(`[`educabR`](https://github.com/SidneyBissoli/educabR)`)`\
\
`# School-level IDEB indicators - early elementary (all editions, long format)`\
`ideb`` ``<-`` `[`get_ideb`](https://sidneybissoli.github.io/educabR/reference/get_ideb.md)`(`\
`  level  ``=`` ``"escola"``,`\
`  stage  ``=`` ``"anos_iniciais"``,`\
`  metric ``=`` ``"indicador"`\
`)`\
\
`# Municipality-level approval rates, filtered to the 2021 and 2023 editions`\
`aprov`` ``<-`` `[`get_ideb`](https://sidneybissoli.github.io/educabR/reference/get_ideb.md)`(`\
`  level  ``=`` ``"municipio"``,`\
`  stage  ``=`` ``"anos_finais"``,`\
`  metric ``=`` ``"aprovacao"``,`\
`  year   ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``2021``, ``2023``)`\
`)`\
\
`# State-level IDEB including EPT integrada students (cut published from IDEB 2025)`\
`emi`` ``<-`` `[`get_ideb`](https://sidneybissoli.github.io/educabR/reference/get_ideb.md)`(`\
`  level  ``=`` ``"estado"``,`\
`  stage  ``=`` ``"ensino_medio_integrado"``,`\
`  metric ``=`` ``"indicador"`\
`)`

### ENEM

\
`# Download a sample for exploration`\
`enem`` ``<-`` `[`get_enem`](https://sidneybissoli.github.io/educabR/reference/get_enem.md)`(``year ``=`` ``2023``, n_max ``=`` ``10000``)`\
\
`# Statistical summary`\
[`enem_summary`](https://sidneybissoli.github.io/educabR/reference/enem_summary.md)`(``enem``)`\
`#> # A tibble: 10 × 10`\
`#>    variable            n n_valid  mean    sd   min   q25 median   q75   max`\
`#>    <chr>           <int>   <int> <dbl> <dbl> <dbl> <dbl>  <dbl> <dbl> <dbl>`\
`#>  1 nu_nota_cn      10000    7281  492.  79.8     0  440.   489.  541.  817.`\
`#>  2 nu_nota_ch      10000    7562  529.  81.7     0  480.   535.  584.  823`\
`#>  3 nu_nota_lc      10000    7562  520.  70.4     0  476.   524.  568.  731.`\
`#>  4 nu_nota_mt      10000    7281  520. 121.      0  426.   507.  608   945.`\
`#>  5 nu_nota_comp1   10000    7562  126.  32.1     0  120    120   160   200`\
`#>  6 nu_nota_comp2   10000    7562  147.  48.4     0  120    160   200   200`\
`#>  7 nu_nota_comp3   10000    7562  124.  41.0     0  100    120   160   200`\
`#>  8 nu_nota_comp4   10000    7562  136.  41.2     0  120    120   160   200`\
`#>  9 nu_nota_comp5   10000    7562  117.  60.0     0   80    120   160   200`\
`#> 10 nu_nota_redacao 10000    7562  649. 201.      0  520    640   820   980`\
\
`# Summary by sex`\
[`enem_summary`](https://sidneybissoli.github.io/educabR/reference/enem_summary.md)`(``enem``, by ``=`` ``"tp_sexo"``)`\
`#> # A tibble: 20 × 11`\
`#>    tp_sexo variable            n n_valid  mean    sd   min   q25 median   q75   max`\
`#>    <chr>   <chr>           <int>   <int> <dbl> <dbl> <dbl> <dbl>  <dbl> <dbl> <dbl>`\
`#>  1 F       nu_nota_cn       7042    5130  485.  76.5     0  435    481.  532   817.`\
`#>  2 M       nu_nota_cn       2958    2151  507.  85.1     0  455.   508.  560.  804.`\
`#>  3 F       nu_nota_ch       7042    5328  527.  78.6     0  480.   532.  579.  784.`\
`#>  4 M       nu_nota_ch       2958    2234  535.  88.2     0  483.   542.  596.  823`\
`#>  5 F       nu_nota_lc       7042    5328  520.  68.2     0  476.   523.  566.  731.`\
`#>  6 M       nu_nota_lc       2958    2234  522.  75.5     0  478.   527.  574.  729.`\
`#>  7 F       nu_nota_mt       7042    5130  509. 116.      0  420.   494.  589   944.`\
`#>  8 M       nu_nota_mt       2958    2151  547. 129.      0  447.   540.  643.  945.`\
`#>  9 F       nu_nota_comp1    7042    5328  128.  30.8     0  120    120   160   200`\
`#> 10 M       nu_nota_comp1    2958    2234  121.  34.6     0  100    120   140   200`\
`#> # ℹ 10 more rows`

### School Census

\
`# Download School Census 2023 - filter by state`\
`censo_sp`` ``<-`` `[`get_censo_escolar`](https://sidneybissoli.github.io/educabR/reference/get_censo_escolar.md)`(``year ``=`` ``2023``, uf ``=`` ``"SP"``)`

### Higher Education

\
`# Higher Education Census - institutions`\
`ies`` ``<-`` `[`get_censo_superior`](https://sidneybissoli.github.io/educabR/reference/get_censo_superior.md)`(``2023``, type ``=`` ``"ies"``)`\
\
`# ENADE microdata: one file per call (file 3 holds the scores in 2023)`\
`enade`` ``<-`` `[`get_enade`](https://sidneybissoli.github.io/educabR/reference/get_enade.md)`(``2023``, arquivo ``=`` ``3``, n_max ``=`` ``10000``)`\
\
`# CAPES graduate programs`\
`programas`` ``<-`` `[`get_capes`](https://sidneybissoli.github.io/educabR/reference/get_capes.md)`(``2023``, type ``=`` ``"programas"``)`

### FUNDEB

\
`# Resource distribution by state`\
`dist`` ``<-`` `[`get_fundeb_distribution`](https://sidneybissoli.github.io/educabR/reference/get_fundeb_distribution.md)`(``2023``, uf ``=`` ``"SP"``)`\
\
`# Enrollment counts`\
`mat`` ``<-`` `[`get_fundeb_enrollment`](https://sidneybissoli.github.io/educabR/reference/get_fundeb_enrollment.md)`(``2023``, uf ``=`` ``"SP"``)`

## Cache

The package uses local caching to avoid repeated downloads:

\
`# Set a permanent cache directory`\
[`set_cache_dir`](https://sidneybissoli.github.io/educabR/reference/set_cache_dir.md)`(``"~/educabR_data"``)`\
\
`# List cached files`\
[`list_cache`](https://sidneybissoli.github.io/educabR/reference/list_cache.md)`(``)`\
\
`# Clear cache`\
[`clear_cache`](https://sidneybissoli.github.io/educabR/reference/clear_cache.md)`(``)`

## Documentation

- [Package website](https://sidneybissoli.github.io/educabR/)
- [Getting
  started](https://sidneybissoli.github.io/educabR/articles/getting-started.html)
- [Basic education
  assessments](https://sidneybissoli.github.io/educabR/articles/basic-education-assessments.html)
- [Higher
  education](https://sidneybissoli.github.io/educabR/articles/higher-education.html)
- [Education
  funding](https://sidneybissoli.github.io/educabR/articles/education-funding.html)
- [Mapping education indicators with
  geobr](https://sidneybissoli.github.io/educabR/articles/mapping-education-with-geobr.html)

## Acknowledgements

An earlier R package with the same name, focused on importing IDEB data,
was developed by [Rodrigo
Borges](https://github.com/rodrigoesborges/edubr) (repository since
renamed to `edubr`).

## Contributing

Bugs and suggestions through the
[issues](https://github.com/SidneyBissoli/educabR/issues). Before
opening a pull request, run
[`devtools::check()`](https://devtools.r-lib.org/reference/check.html).

## License

MIT
