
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

**The package is being rebuilt and is not ready for use.** The
[milestones](https://github.com/tadascience/gagnant/milestones) show
what is planned, starting with files and OCR.

## Installation

You can install the development version of gagnant from GitHub with:

``` r
pak::pak("tadascience/gagnant")
```

gagnant needs an API key from Mistral, in the `MISTRAL_API_KEY`
environment variable.

## Previously mistral.ai

This package was called `mistral.ai` until December 2026. Its last
version is still available:

``` r
pak::pak("tadascience/gagnant@mistral.ai-final")
```
