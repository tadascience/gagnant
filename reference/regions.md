# Process data in the European Union or in the United States

By default, requests go to `api.mistral.ai`, and Mistral does not commit
to a place where they are processed. Set the `MISTRAL_REGION`
environment variable to use an address where the models run in one
region:

- `eu`: the European Union, and other countries of the European Free
  Trade Association.

- `us`: the United States.

Set it in `.Renviron`, next to `MISTRAL_API_KEY`, or with
`Sys.setenv(MISTRAL_REGION = "eu")` for the session. All the functions
then use this address, and **never another one**: what is not available
there is an error. Mistral charges more for these addresses.

## What is available

[`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md),
[`ocr()`](https://tada.science/gagnant/reference/ocr.md),
[`tool_ocr()`](https://tada.science/gagnant/reference/tool_ocr.md),
[`embeddings()`](https://tada.science/gagnant/reference/embeddings.md),
[`moderate()`](https://tada.science/gagnant/reference/moderate.md),
[`code_complete()`](https://tada.science/gagnant/reference/code_complete.md),
[`transcribe()`](https://tada.science/gagnant/reference/transcribe.md)
and [`speak()`](https://tada.science/gagnant/reference/speak.md), with
the models of the region:
[`models()`](https://tada.science/gagnant/reference/models.md) lists
them. In December 2026, `us` has none for
[`embeddings()`](https://tada.science/gagnant/reference/embeddings.md),
[`moderate()`](https://tada.science/gagnant/reference/moderate.md) and
[`code_complete()`](https://tada.science/gagnant/reference/code_complete.md).

What Mistral has to keep is not available: conversations, libraries,
search indexes, prompts, skills and workflows. Mistral's documentation
says the same of files and batches.

## Documents

[`ocr()`](https://tada.science/gagnant/reference/ocr.md) sends a local
document in the request, rather than uploading it, so `keep = TRUE` is
not possible.

## What it does not change

Your account, your keys, and what Mistral records about your usage are
not in the region. See [Mistral's
documentation](https://docs.mistral.ai/inference/regional-inference).

## Examples

``` r
if (FALSE) { # \dontrun{
Sys.setenv(MISTRAL_REGION = "eu")
models()
ocr("report.pdf")

# the global address again
Sys.unsetenv("MISTRAL_REGION")
} # }
```
