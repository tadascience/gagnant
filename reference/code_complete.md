# Complete code

`code_complete()` writes the code that comes after `prompt`, or between
`prompt` and `suffix`. To ask for code in words, use
[`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md).

## Usage

``` r
code_complete(
  prompt,
  suffix = NULL,
  ...,
  model = "codestral-latest",
  temperature = NULL,
  max_tokens = NULL,
  stop = NULL,
  stream = FALSE,
  options = list()
)
```

## Arguments

- prompt:

  The code before the gap, as a string.

- suffix:

  The code after the gap, as a string.

- ...:

  These dots are for future extensions and must be empty.

- model:

  The model to use. See
  [`models()`](https://tada.science/gagnant/reference/models.md).

- temperature:

  Higher values make the reply more random. The API recommends values
  between 0 and 0.7.

- max_tokens:

  Maximum number of tokens in the reply.

- stop:

  Strings that end the completion, such as `"\n\n"`.

- stream:

  Show the reply as it is written? `TRUE` prints the text, and returns
  the result invisibly. A function is called with each new piece of text
  instead. The result is the same as without streaming.

- options:

  Other fields of the request, as a named list.

## Value

A `gagnant_chat` object, as from
[`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md).
Get the code with
[`chat_text()`](https://tada.science/gagnant/reference/chat_results.md).

## Examples

``` r
if (FALSE) { # \dontrun{
code <- code_complete(
  "celsius <- function(fahrenheit) {\n",
  suffix = "\n}\ncelsius(212)",
  max_tokens = 50
)
chat_text(code)
} # }
```
