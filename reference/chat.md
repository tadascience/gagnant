# Chat with the Mistral api

Chat with the Mistral api

stream

## Usage

``` r
chat(..., model = "mistral-tiny", error_call = current_env())

stream(..., model = "mistral-tiny", error_call = current_env())
```

## Arguments

- ...:

  messages, see
  [`as_messages()`](http://mistral.tada.science/reference/as_messages.md).

- model:

  which model to use. See
  [`models()`](http://mistral.tada.science/reference/models.md) for more
  information about which models are available.

- error_call:

  The execution environment of a currently running function, e.g.
  `caller_env()`. The function will be mentioned in error messages as
  the source of the error. See the `call` argument of
  [`abort()`](https://rlang.r-lib.org/reference/abort.html) for more
  information.

## Value

A tibble with columns `role` and `content` with class `chat_tibble`

## Examples

``` r

if (FALSE) { # \dontrun{
  res <- chat("What are the top 5 R packages ?")
  res

  # use the result from a previous chat() to continue the
  # conversation
  chat(res, "Why do people love them so much ?")
} # }
```
