# Work with the reply of a model

- `chat_text()` gives the text of the reply, without the reasoning that
  some models return.

- `chat_data()` gives the data of a reply to a prompt with a `schema`.

- `chat_usage()` gives the number of tokens used.

## Usage

``` r
chat_text(x)

chat_data(x)

chat_usage(x)
```

## Arguments

- x:

  A result of
  [`chat_complete()`](http://mistral.tada.science/reference/chat_complete.md),
  or a conversation from
  [`conversation_start()`](http://mistral.tada.science/reference/conversations.md).

## Value

- `chat_text()`: a string, or one string per reply when several were
  asked for with `n`. It is empty when the model only calls tools.

- `chat_data()`: a list. In it, arrays of objects are tibbles, and other
  arrays are vectors when their values have the same type. An empty
  array has the columns, or the type, that the `schema` describes: a
  table without rows is still a tibble.

- `chat_usage()`: a tibble with one row, and the columns `model`,
  `prompt_tokens`, `completion_tokens` and `total_tokens`.

## Examples

``` r
if (FALSE) {
reply <- chat_complete("What is the capital of France?")
chat_text(reply)
chat_usage(reply)
}
```
