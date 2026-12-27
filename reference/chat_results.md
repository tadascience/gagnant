# Work with the reply of a model

- `chat_text()` gives the text of the reply, without the reasoning that
  some models return.

- `chat_data()` gives the data of a reply to a prompt with a `schema`.

- `chat_sources()` gives the documents and web pages that the reply
  refers to, when a tool that runs at Mistral found them, such as the
  search of a library.

- `chat_usage()` gives the number of tokens used.

## Usage

``` r
chat_text(x)

chat_data(x)

chat_sources(x)

chat_usage(x)
```

## Arguments

- x:

  A result of
  [`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md),
  or a conversation from
  [`conversation_start()`](https://tada.science/gagnant/reference/conversations.md).

## Value

- `chat_text()`: a string, or one string per reply when several were
  asked for with `n`. It is empty when the model only calls tools.

- `chat_data()`: a list. In it, arrays of objects are tibbles, and other
  arrays are vectors when their values have the same type. An empty
  array has the columns, or the type, that the `schema` describes: a
  table without rows is still a tibble.

- `chat_sources()`: a tibble with one row per source, and the columns
  `title`, `url`, `description` and `tool`. It has no rows when the
  reply does not refer to any source, which does not mean that the model
  did not use one. For a library, `url` is not a web address but the
  `id` of the document in
  [`library_documents()`](https://tada.science/gagnant/reference/libraries.md).

- `chat_usage()`: a tibble with one row, and the columns `model`,
  `prompt_tokens`, `completion_tokens`, `connector_tokens` and
  `total_tokens`. `connector_tokens` are those of the tools that run at
  Mistral.

## Examples

``` r
if (FALSE) { # \dontrun{
reply <- chat_complete("What is the capital of France?")
chat_text(reply)
chat_usage(reply)
} # }
```
