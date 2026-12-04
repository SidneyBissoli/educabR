# educabR

[![CRAN
status](https://www.r-pkg.org/badges/version/educabR)](https://CRAN.R-project.org/package=educabR)
[![CRAN
downloads](https://cranlogs.r-pkg.org/badges/grand-total/educabR)](https://CRAN.R-project.org/package=educabR)
[![R-CMD-check](https://github.com/SidneyBissoli/educabR/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/SidneyBissoli/educabR/actions/workflows/R-CMD-check.yaml)
[![codecov](https://codecov.io/gh/SidneyBissoli/educabR/branch/main/graph/badge.svg)](https://app.codecov.io/gh/SidneyBissoli/educabR)
[![Lifecycle:
stable](https://img.shields.io/badge/lifecycle-stable-brightgreen.svg)](https://lifecycle.r-lib.org/articles/stages.html#stable)

🇺🇸 [Read in
English](https://github.com/SidneyBissoli/educabR/blob/main/README.md)

O **educabR** dá acesso direto aos principais dados educacionais
públicos do Brasil — do censo escolar e exames nacionais a indicadores
universitários e financiamento da educação — tudo de dentro do R. Sem
downloads manuais, sem navegar portais do governo: basta escolher o
dataset, o ano, e receber uma tabela limpa, pronta para análise.

O pacote cobre 14 conjuntos de dados publicados pelo INEP, FNDE, CAPES e
STN, abrangendo educação básica, educação superior, pós-graduação e
financiamento via FUNDEB.

> **Projeto independente.** O educabR não tem vínculo com o INEP, o
> FNDE, a CAPES ou o Tesouro Nacional (STN) nem é endossado por eles. Os
> dados são desses órgãos, baixados dos portais oficiais como
> publicados.

## Perguntas que ele responde

- *“Qual pacote R baixa microdados do ENEM, SAEB e Censo Escolar do
  INEP?”* —
  [`get_enem()`](https://sidneybissoli.github.io/educabR/reference/get_enem.md),
  [`get_saeb()`](https://sidneybissoli.github.io/educabR/reference/get_saeb.md),
  [`get_censo_escolar()`](https://sidneybissoli.github.io/educabR/reference/get_censo_escolar.md);
  o ENEM vai até 1998 e o Censo Escolar até 1995.
- *“Como obter os resultados do Ideb por município e por escola?”* —
  [`get_ideb()`](https://sidneybissoli.github.io/educabR/reference/get_ideb.md)
  (`level = "municipio"` ou `"escola"`) e
  [`get_ideb_series()`](https://sidneybissoli.github.io/educabR/reference/get_ideb_series.md)
  para a série histórica.
- *“O que existe para o Censo da Educação Superior e o ENADE em R?”* —
  [`get_censo_superior()`](https://sidneybissoli.github.io/educabR/reference/get_censo_superior.md),
  [`get_enade()`](https://sidneybissoli.github.io/educabR/reference/get_enade.md)
  e os indicadores de qualidade
  [`get_conceito_enade()`](https://sidneybissoli.github.io/educabR/reference/get_conceito_enade.md),
  [`get_cpc()`](https://sidneybissoli.github.io/educabR/reference/get_cpc.md),
  [`get_idd()`](https://sidneybissoli.github.io/educabR/reference/get_idd.md)
  e
  [`get_igc()`](https://sidneybissoli.github.io/educabR/reference/get_igc.md).
- *“Quanto do FUNDEB foi para cada estado?”* —
  [`get_fundeb_distribution()`](https://sidneybissoli.github.io/educabR/reference/get_fundeb_distribution.md)
  e
  [`get_fundeb_enrollment()`](https://sidneybissoli.github.io/educabR/reference/get_fundeb_enrollment.md).
- *“Quais programas de pós a CAPES avalia, e com que notas?”* —
  [`get_capes()`](https://sidneybissoli.github.io/educabR/reference/get_capes.md).
- *“Que edições existem de um conjunto, antes de eu baixar qualquer
  coisa?”* —
  [`available_years()`](https://sidneybissoli.github.io/educabR/reference/available_years.md),
  [`list_censo_files()`](https://sidneybissoli.github.io/educabR/reference/list_censo_files.md),
  [`list_ideb_available()`](https://sidneybissoli.github.io/educabR/reference/list_ideb_available.md).

Os dados vêm direto dos órgãos no momento da chamada: sem conta, sem
chave de API, sem projeto em nuvem. Nomes de coluna, valores categóricos
e texto livre ficam em português, exatamente como o órgão publica.

## Como ele se compara

O Base dos Dados e o `microdadosBrasil` são as respostas usuais para
“dados de educação do Brasil em R”, e o `educabR` não substitui nenhum
dos dois — os três ocupam lugares diferentes. A comparação inteira, com
a cobertura de cada conjunto e um exemplo medido, está em [**educabR and
the
alternatives**](https://sidneybissoli.github.io/educabR/articles/educabr-and-the-alternatives.html)
(em inglês). Em resumo:

|  | o que é | quando preferir |
|----|----|----|
| **educabR** (CRAN) | Baixa e trata o que INEP, FNDE, CAPES e STN publicam; devolve tibbles | A pergunta é de educação, em R, e você não quer configurar nada |
| [basedosdados](https://CRAN.R-project.org/package=basedosdados) (CRAN) | Cliente R do data lake curado do Base dos Dados, consultado por BigQuery | A pergunta cruza domínios e você tem um projeto no Google Cloud |
| [microdadosBrasil](https://github.com/lucasmation/microdadosBrasil) (GitHub) | Lê os arquivos clássicos de microdados; a cobertura do INEP para em 2014, último commit em 2019 | Você precisa dos arquivos pré-2015 que ele já mapeia — em especial o Censo da Educação Superior antes de 2009 |

## Exemplo rápido

Mapa do IDEB por estado em poucas linhas:

\
`# instalar pacote "pacman" se não estiver instalado`\
`if`` ``(``!`[`require`](https://rdrr.io/r/base/library.html)`(`[`"pacman"`](https://github.com/trinker/pacman)`)``)`` `[`install.packages`](https://rdrr.io/r/utils/install.packages.html)`(``"pacman"``)`\
\
`# instalar e/ou carregar pacotes`\
`p_load``(`\
`  ``educabR``,`\
`  ``geobr``,`\
`  ``tidyverse`\
`)`\
\
`# ler dados do IDEB`\
`ideb`` ``<-`` `[`get_ideb`](https://sidneybissoli.github.io/educabR/reference/get_ideb.md)`(`\
`  level  ``=`` ``"estado"``, `\
`  stage  ``=`` ``"anos_iniciais"``, `\
`  metric ``=`` ``"indicador"``, `\
`  year   ``=`` ``2023`\
`  ``)`\
\
`# ler dados espaciais`\
`states`` ``<-`` ``read_state``(``year ``=`` ``2020``, showProgress ``=`` ``FALSE``)`\
\
`# plotar dados`\
`states`` ``|>`\
`  ``left_join``(``ideb``, by ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"abbrev_state"`` ``=`` ``"uf_sigla"``)``)`` ``|>`\
`  ``drop_na``(``)`` ``|>`\
`  `[`filter`](https://rdrr.io/r/stats/filter.html)`(``rede`` ``==`` ``"Pública"`` ``&`` ``indicador`` ``==`` ``"IDEB"``)`` ``|>`\
`  ``ggplot``(``)`` ``+`\
`  ``geom_sf``(``aes``(``fill ``=`` ``valor``)``, color ``=`` ``"white"``, size ``=`` ``.2``)`` ``+`\
`  ``scale_fill_distiller``(``palette ``=`` ``"YlGn"``, direction ``=`` ``1``, name ``=`` ``"IDEB"``)`` ``+`\
`  ``labs``(`\
`    title    ``=`` ``"IDEB - rede pública de ensino - 2023"``,`\
`    subtitle ``=`` ``"Anos iniciais (1º - 4º) por estado"`\
`  ``)`` ``+`\
`  ``theme_void``(``)`

![](reference/figures/README-quick-example-pt.png)

## Instalação

Instale do CRAN:

\
[`install.packages`](https://rdrr.io/r/utils/install.packages.html)`(``"educabR"``)`

Ou instale a versão de desenvolvimento do GitHub:

\
`# install.packages("remotes")`\
`remotes``::`[`install_github`](https://remotes.r-lib.org/reference/install_github.html)`(``"SidneyBissoli/educabR"``)`

## Funcionalidades

### Educação Básica

| Dataset | Função | Anos disponíveis |
|----|----|----|
| IDEB - Índice de Desenvolvimento da Educação Básica | [`get_ideb()`](https://sidneybissoli.github.io/educabR/reference/get_ideb.md), [`get_ideb_series()`](https://sidneybissoli.github.io/educabR/reference/get_ideb_series.md) | 2017, 2019, 2021, 2023, 2025 |
| ENEM - Exame Nacional do Ensino Médio | [`get_enem()`](https://sidneybissoli.github.io/educabR/reference/get_enem.md), [`get_enem_itens()`](https://sidneybissoli.github.io/educabR/reference/get_enem_itens.md) | 1998-2025 |
| Censo Escolar | [`get_censo_escolar()`](https://sidneybissoli.github.io/educabR/reference/get_censo_escolar.md) | 1995-2024 |
| SAEB - Sistema de Avaliação da Educação Básica | [`get_saeb()`](https://sidneybissoli.github.io/educabR/reference/get_saeb.md) | 2011-2023 (bienal) |
| ENCCEJA - Exame Nacional de Certificação de Jovens e Adultos | [`get_encceja()`](https://sidneybissoli.github.io/educabR/reference/get_encceja.md) | 2014, 2017-2020, 2022-2025 |
| ENEM por Escola (descontinuado) | [`get_enem_escola()`](https://sidneybissoli.github.io/educabR/reference/get_enem_escola.md) | 2005-2015 |

### Educação Superior

| Dataset | Função | Anos disponíveis |
|----|----|----|
| Censo da Educação Superior | [`get_censo_superior()`](https://sidneybissoli.github.io/educabR/reference/get_censo_superior.md) | 2009-2024 |
| ENADE - Exame Nacional de Desempenho dos Estudantes | [`get_enade()`](https://sidneybissoli.github.io/educabR/reference/get_enade.md) | 2004-2019, 2021-2023 |
| Conceito Enade - indicador do ENADE por curso | [`get_conceito_enade()`](https://sidneybissoli.github.io/educabR/reference/get_conceito_enade.md) | 2004-2019, 2021-2023, 2025 |
| IDD - Indicador de Diferença entre os Desempenhos | [`get_idd()`](https://sidneybissoli.github.io/educabR/reference/get_idd.md) | 2014-2023 |
| CPC - Conceito Preliminar de Curso | [`get_cpc()`](https://sidneybissoli.github.io/educabR/reference/get_cpc.md) | 2007-2023 |
| IGC - Índice Geral de Cursos | [`get_igc()`](https://sidneybissoli.github.io/educabR/reference/get_igc.md) | 2007-2023 |

### Pós-Graduação

| Dataset | Função | Anos disponíveis |
|----|----|----|
| CAPES - Programas, discentes, docentes | [`get_capes()`](https://sidneybissoli.github.io/educabR/reference/get_capes.md) | 2013-2024 |

### Financiamento da Educação

| Dataset | Função | Anos disponíveis |
|----|----|----|
| FUNDEB - Distribuição de recursos | [`get_fundeb_distribution()`](https://sidneybissoli.github.io/educabR/reference/get_fundeb_distribution.md) | 2007-2026 |
| FUNDEB - Matrículas | [`get_fundeb_enrollment()`](https://sidneybissoli.github.io/educabR/reference/get_fundeb_enrollment.md) | 2007-2026 |

## Exemplos

### IDEB

\
[`library`](https://rdrr.io/r/base/library.html)`(`[`educabR`](https://github.com/SidneyBissoli/educabR)`)`\
\
`# Indicadores do IDEB por escola - anos iniciais (todas as edições, formato longo)`\
`ideb`` ``<-`` `[`get_ideb`](https://sidneybissoli.github.io/educabR/reference/get_ideb.md)`(`\
`  level  ``=`` ``"escola"``,`\
`  stage  ``=`` ``"anos_iniciais"``,`\
`  metric ``=`` ``"indicador"`\
`)`\
\
`# Taxas de aprovação por município, filtradas às edições 2021 e 2023`\
`aprov`` ``<-`` `[`get_ideb`](https://sidneybissoli.github.io/educabR/reference/get_ideb.md)`(`\
`  level  ``=`` ``"municipio"``,`\
`  stage  ``=`` ``"anos_finais"``,`\
`  metric ``=`` ``"aprovacao"``,`\
`  year   ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``2021``, ``2023``)`\
`)`\
\
`# IDEB estadual incluindo estudantes da EPT integrada (recorte publicado a partir do IDEB 2025)`\
`emi`` ``<-`` `[`get_ideb`](https://sidneybissoli.github.io/educabR/reference/get_ideb.md)`(`\
`  level  ``=`` ``"estado"``,`\
`  stage  ``=`` ``"ensino_medio_integrado"``,`\
`  metric ``=`` ``"indicador"`\
`)`

### ENEM

\
`# Baixar amostra para exploração`\
`enem`` ``<-`` `[`get_enem`](https://sidneybissoli.github.io/educabR/reference/get_enem.md)`(``year ``=`` ``2023``, n_max ``=`` ``10000``)`\
\
`# Resumo estatístico`\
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
`# Resumo por sexo`\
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

### Censo Escolar

\
`# Baixar Censo Escolar 2023 - filtrar por estado`\
`censo_sp`` ``<-`` `[`get_censo_escolar`](https://sidneybissoli.github.io/educabR/reference/get_censo_escolar.md)`(``year ``=`` ``2023``, uf ``=`` ``"SP"``)`

### Educação Superior

\
`# Censo da Educação Superior - instituições`\
`ies`` ``<-`` `[`get_censo_superior`](https://sidneybissoli.github.io/educabR/reference/get_censo_superior.md)`(``2023``, type ``=`` ``"ies"``)`\
\
`# Microdados do ENADE: um arquivo por chamada (o arquivo 3 tem as notas em 2023)`\
`enade`` ``<-`` `[`get_enade`](https://sidneybissoli.github.io/educabR/reference/get_enade.md)`(``2023``, arquivo ``=`` ``3``, n_max ``=`` ``10000``)`\
\
`# Programas de pós-graduação (CAPES)`\
`programas`` ``<-`` `[`get_capes`](https://sidneybissoli.github.io/educabR/reference/get_capes.md)`(``2023``, type ``=`` ``"programas"``)`

### FUNDEB

\
`# Distribuição de recursos por estado`\
`dist`` ``<-`` `[`get_fundeb_distribution`](https://sidneybissoli.github.io/educabR/reference/get_fundeb_distribution.md)`(``2023``, uf ``=`` ``"SP"``)`\
\
`# Matrículas`\
`mat`` ``<-`` `[`get_fundeb_enrollment`](https://sidneybissoli.github.io/educabR/reference/get_fundeb_enrollment.md)`(``2023``, uf ``=`` ``"SP"``)`

## Cache

O pacote usa cache local para evitar downloads repetidos:

\
`# Definir diretório de cache permanente`\
[`set_cache_dir`](https://sidneybissoli.github.io/educabR/reference/set_cache_dir.md)`(``"~/educabR_data"``)`\
\
`# Ver arquivos em cache`\
[`list_cache`](https://sidneybissoli.github.io/educabR/reference/list_cache.md)`(``)`\
\
`# Limpar cache`\
[`clear_cache`](https://sidneybissoli.github.io/educabR/reference/clear_cache.md)`(``)`

## Documentação

- [Site do pacote](https://sidneybissoli.github.io/educabR/)
- [Primeiros
  passos](https://sidneybissoli.github.io/educabR/articles/getting-started.html)
- [Avaliações da educação
  básica](https://sidneybissoli.github.io/educabR/articles/basic-education-assessments.html)
- [Educação
  superior](https://sidneybissoli.github.io/educabR/articles/higher-education.html)
- [Financiamento da
  educação](https://sidneybissoli.github.io/educabR/articles/education-funding.html)
- [Mapas de indicadores educacionais com
  geobr](https://sidneybissoli.github.io/educabR/articles/mapping-education-with-geobr.html)

## Agradecimentos

Um pacote R anterior com o mesmo nome, focado na importação de dados do
IDEB, foi desenvolvido por [Rodrigo
Borges](https://github.com/rodrigoesborges/edubr) (repositório depois
renomeado para `edubr`).

## Como contribuir

Defeitos e sugestões pelas
[issues](https://github.com/SidneyBissoli/educabR/issues). Antes de
abrir um pull request, rode
[`devtools::check()`](https://devtools.r-lib.org/reference/check.html).

## Licença

MIT
