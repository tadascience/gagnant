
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
```

The result is a tibble away, with one row per page:

``` r
pages <- ocr_pages(doc)
pages

# which pages mention a word?
pages$page[grepl("ImageNet", pages$markdown)]
```

It can be used in an [ellmer](https://ellmer.tidyverse.org) chat, with
any provider. Pages are marked, so that each extracted value can be
traced to its page:

``` r
library(ellmer)

chat <- chat_mistral()
chat$chat("What is the main finding? Cite the page.", as_content(doc))

chat$chat_structured(
  "List the datasets used in the experiments.",
  type = type_array(type_object(
    name = type_string(),
    page = type_integer("Page where the dataset is mentioned"),
    quote = type_string("The sentence that mentions it, word for word")
  ))
)
```

A local file is uploaded to Mistral, then deleted from their servers
once it has been processed, unless you ask to keep it.

## Previously mistral.ai

This package was called `mistral.ai` until December 2026. Its last
version is still available:

``` r
pak::pak("tadascience/gagnant@mistral.ai-final")
```
