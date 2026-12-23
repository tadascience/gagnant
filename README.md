
<!-- README.md is generated from README.Rmd. Please edit that file -->

# gagnant <img src="man/figures/logo.svg" align="right" height="139" alt="gagnant hex sticker" />

<!-- badges: start -->

[![R-CMD-check](https://github.com/tadascience/gagnant/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/tadascience/gagnant/actions/workflows/R-CMD-check.yaml)
<!-- badges: end -->

gagnant is an **unofficial** R client for the [Mistral AI
API](https://docs.mistral.ai/api). It is not affiliated with, nor
endorsed by, Mistral AI.

The goal is a complete way to use Mistral from R: documents, chat,
conversations, agents, batch and audio, designed to work together. It
stands on its own, and will also plug into
[ellmer](https://ellmer.tidyverse.org) chats.

**The package is in development.** Files and OCR come first, and the
[milestones](https://github.com/tadascience/gagnant/milestones) show
what is planned next.

## Installation

You can install the development version of gagnant from GitHub with:

``` r
pak::pak("tadascience/gagnant")
```

gagnant needs an API key from Mistral, in the `MISTRAL_API_KEY`
environment variable.

## From a scanned PDF to a chat

`ocr()` reads a document: a file, or a URL as here with a paper from
arXiv.

``` r
library(gagnant)

doc <- ocr("https://arxiv.org/pdf/2201.04234", pages = 1:4)
doc
#> <gagnant_ocr> https://arxiv.org/pdf/2201.04234
#> 4 pages, 1 figure, 18,439 characters [mistral-ocr-latest]
#> arXiv:2201.04234v3 [cs.LG] 15 Oct 2022 Published as a conference paper at ICLR …
```

`ocr_pages()` turns the result into a tibble, with one row per page:

``` r
pages <- ocr_pages(doc)
pages
#> # A tibble: 4 × 10
#>    page markdown       header footer width height   dpi images tables hyperlinks
#>   <int> <chr>          <chr>  <chr>  <int>  <int> <int> <list> <list> <list>
#> 1     1 "arXiv:2201.0… <NA>   <NA>     791   1023    93 <list> <list> <chr [6]>
#> 2     2 "Published as… <NA>   <NA>     791   1023    93 <list> <list> <chr [0]>
#> 3     3 "Published as… <NA>   <NA>     791   1023    93 <list> <list> <chr [0]>
#> 4     4 "Published as… <NA>   <NA>     791   1023    93 <list> <list> <chr [0]>

# which pages mention a word?
pages$page[grepl("ImageNet", pages$markdown)]
#> [1] 1 3
```

The document can go in an [ellmer](https://ellmer.tidyverse.org) chat,
with any provider. Pages are marked, so that the model can say which
page its answer comes from:

``` r
chat <- ellmer::chat_mistral()
chat$chat("What is the main finding? Cite the page.", as_content(doc))
```

With `chat_mistral()`, ellmer 0.5.2 can fail with “must be made up
strings or \<content\> objects, not a list”: it does not read every form
of reply that Mistral sends.

A local file is uploaded to Mistral, then deleted from their servers
once it has been processed, unless you ask to keep it.

## Previously mistral.ai

This package was called `mistral.ai` until December 2026. Its last
version is still available:

``` r
pak::pak("tadascience/gagnant@mistral.ai-final")
```
