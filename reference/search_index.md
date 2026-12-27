# Search in many documents

A search index keeps the text of documents at Mistral, and finds the
passages that answer a question. It does not need a conversation, unlike
a [library](https://tada.science/gagnant/reference/libraries.md).

**Experimental**: Mistral presents this part of its API as a public
preview.

- `index_create()` creates an index, and waits until it is ready.

- `index_add()` adds documents. The text is cut in passages, and their
  [`embeddings()`](https://tada.science/gagnant/reference/embeddings.md)
  are computed, which costs tokens.

- `index_search()` finds passages, with their document and their page.

- `index_list()` lists the indexes, and `index_get()` retrieves one.

- `index_remove()` removes documents.

- `index_delete()` deletes an index, with all its documents.

## Usage

``` r
index_create(
  name,
  ...,
  fields = NULL,
  model = "mistral-embed",
  dimension = 1024,
  timeout = 120
)

index_get(index)

index_list(max = Inf)

index_add(index, documents, ..., fields = NULL, size = 2000)

index_search(
  index,
  query,
  ...,
  n = 10,
  method = c("both", "meaning", "words"),
  filter = NULL
)

index_remove(index, document_id)

index_delete(index)
```

## Arguments

- name:

  The name: at most 32 lowercase letters, digits and `_`.

- ...:

  These dots are for future extensions and must be empty.

- fields:

  For `index_create()`, the fields of the documents that can be used in
  a filter: a named vector of types, such as
  `c(year = "int", topic = "keyword")`. For `index_add()`, their values:
  a data frame with one row per document.

- model, dimension:

  The model for the
  [`embeddings()`](https://tada.science/gagnant/reference/embeddings.md),
  and their size.

- timeout:

  Maximum time to wait, in seconds.

- index:

  An index, from `index_create()` or from the `index` column of
  `index_list()`. Its name also works.

- max:

  Maximum number of indexes to list.

- documents:

  The documents: a result of
  [`ocr()`](https://tada.science/gagnant/reference/ocr.md), a list of
  them, or a character vector of texts. The names identify the
  documents: they are needed for texts, and the default for a result of
  [`ocr()`](https://tada.science/gagnant/reference/ocr.md) is its file.
  A document that is already in the index is replaced.

- size:

  Maximum number of characters in a passage. A passage is never on
  several pages.

- query:

  What to look for, as a string.

- n:

  Maximum number of passages, at most 100.

- method:

  How to search: by meaning, by words, or both.

- filter:

  Only search in some documents or pages. See the section below.

- document_id:

  Identifiers of documents, from `index_add()` or `index_search()`.

## Value

- `index_create()` and `index_get()`: a `gagnant_index` object, a list
  with the fields that the API returned.

- `index_add()`: a tibble with one row per document, and the columns
  `document`, `document_id` and `passages`, invisibly.

- `index_search()`: a tibble with one row per passage, the best first,
  and the columns `document`, `page`, `text`, `score`, `document_id` and
  `passage`, which holds all the fields that the API returned.

- `index_list()`: a tibble. The `index` column holds the objects.

- `index_remove()` and `index_delete()`: `NULL`, invisibly.

## What Mistral keeps

The text of the documents stays on Mistral's servers until you delete
it. `index_delete()` cannot be undone.

## Filters

With a named list, such as
`list(year = 2014, topic = c("size", "diet"))`, all the fields must have
one of these values. The names are `page`, or some of the `fields` of
the index. For more, such as a range, give a filter as in the
[API](https://docs.mistral.ai/studio/search/search-index/basic-operations),
such as `list(type = "range", field = "year", gte = 2014)`.

## Examples

``` r
if (FALSE) { # \dontrun{
files <- list.files("penguins", full.names = TRUE)
docs <- lapply(files, ocr)

index <- index_create("penguins")
index_add(index, docs)

found <- index_search(index, "What do chinstrap penguins eat?", n = 5)
found[c("document", "page", "text")]

# answer from these passages
chat_complete(
  paste0("[", found$document, ", page ", found$page, "]\n", found$text, collapse = "\n\n"),
  "What do chinstrap penguins eat? Give the document and the page."
)

index_delete(index)
} # }
```
