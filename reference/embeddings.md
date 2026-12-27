# Turn text into numbers that capture its meaning

An embedding is a vector of numbers. Texts with a similar meaning have
similar vectors, even without any word in common. This is useful to
search by meaning, to find groups of texts, or as the input of a model.

## Usage

``` r
embeddings(text, model = "mistral-embed", dimension = NULL, options = list())
```

## Arguments

- text:

  A character vector, without missing values or empty strings.

- model:

  The model to use: `"mistral-embed"`, or `"codestral-embed"` for code.
  Only compare embeddings that come from the same model.

- dimension:

  Number of values for each text, for the models that let you choose,
  such as `"codestral-embed"`. By default, Mistral decides.

- options:

  A named list with other fields of the request.

## Value

A numeric matrix with one row per text, in the same order. The names of
`text` are the names of the rows.

## Details

Long inputs are split into several requests, sent one after the other.
If one of them fails, there is no result. A single text that is too long
for the model is an error of the API: split it first, for example by
page with
[`ocr_pages()`](https://tada.science/gagnant/reference/ocr_results.md).

## Examples

``` r
if (FALSE) { # \dontrun{
# the pages that are closest to a question
pages <- ocr_pages(ocr("report.pdf"))
x <- embeddings(pages$markdown)
question <- embeddings("How did the number of employees change?")

cosine <- function(x, y) {
  tcrossprod(x, y) / tcrossprod(sqrt(rowSums(x^2)), sqrt(rowSums(y^2)))
}
pages$page[order(cosine(x, question), decreasing = TRUE)]
} # }
```
