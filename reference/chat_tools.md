# Let a model ask for R functions to be called

A model cannot run anything by itself. It can ask for a tool to be
called, and use the result that you send back:

1.  `tool_function()` describes an R function to the model. Give it in
    the `tools` argument of
    [`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md).

2.  `chat_tool_calls()` shows which calls the model asks for in its
    reply. **None has run at this point.**

3.  `chat_tool_results()` **runs the functions**, and returns their
    results. Give them to
    [`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md),
    without a prompt, for the model to continue.

The model may then ask for more calls: repeat the last step until
`chat_tool_calls()` has no rows.

## Usage

``` r
tool_function(fn, description, parameters = NULL, name = NULL)

chat_tool_calls(x)

chat_tool_results(x, tools)
```

## Arguments

- fn:

  A function. Its result is sent as it is when it is a string, as text
  when it comes from
  [`ocr()`](https://tada.science/gagnant/reference/ocr.md), and as JSON
  otherwise.

- description:

  What the function does, and when to use it. The model chooses from
  this.

- parameters:

  What the arguments are, for the model. One of:

  - a named list with a description for each argument that the model can
    use. The rest comes from the function: see below.

  - `NULL`, for all the arguments of the function, without descriptions.

  - a [JSON schema](https://json-schema.org) of type object: a string of
    JSON, or the same as an R list. It is sent as it is.

- name:

  The name of the tool for the model. By default, the name of the
  function.

- x:

  A result of
  [`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md),
  or a conversation from
  [`conversation_start()`](https://tada.science/gagnant/reference/conversations.md).

- tools:

  A tool from `tool_function()`, or a list of them.

## Value

- `tool_function()`: a `gagnant_tool` object, which can still be called
  like the function.

- `chat_tool_calls()`: a tibble with one row per call, and the columns
  `id`, `name` and `arguments`, a list-column. Arguments that are not
  valid JSON are left as a string.

- `chat_tool_results()`: a `gagnant_tool_results` object, for
  [`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md)
  or
  [`conversation_append()`](https://tada.science/gagnant/reference/conversations.md).
  Its `results` are a tibble with the columns `id`, `name`, `content`
  and `is_error`. When a function fails, there is a warning, and the
  model receives the message of the error.

## Arguments of a tool

`tool_function()` finds the type of each argument in its default value,
without running any code. An argument without a default is required.

|  |  |
|----|----|
| In the function | For the model |
| `x` | text, required |
| `x = "a"`, `x = NULL` | text |
| `x = 1L` | whole number |
| `x = 0.5` | number |
| `x = TRUE` | true or false |
| `x = c("a", "b")` | one of these, as with [`match.arg()`](https://rdrr.io/r/base/match.arg.html) |

When this is not right, give a list with the type instead of the
description: `list(type = "dbl", description = "Price in euros")`. This
is needed for a number without a default, and for other defaults, such
as [`Sys.Date()`](https://rdrr.io/r/base/Sys.time.html) or `c(1, 2)`.
The list can have other fields of a JSON schema, such as `enum` or
`minimum`. The types are:

- `"character"`, `"string"`, `"str"` or `"chr"`

- `"integer"` or `"int"`

- `"numeric"`, `"number"`, `"double"` or `"dbl"`

- `"logical"`, `"boolean"`, `"bool"` or `"lgl"`

An argument is **a single value, unless its type ends with `[]`**: with
`"int[]"`, the function receives a vector of whole numbers. `enum` then
has the possible elements. Print the tool to see the result.

`"object"` is for a named list, and `"object[]"` for a tibble, with the
elements or the columns in `properties`:

    list(type = "object[]", properties = list(
      name = list(type = "chr"),
      age = list(type = "int")
    ))

There are no dates in JSON: describe a text, such as "A date, as
2026-12-23", and convert it in the function.

The model cannot use the arguments that a list of descriptions leaves
out.

## Safety

The model chooses the arguments, and what it has read can influence it,
such as instructions hidden in a document. Look at `chat_tool_calls()`
before running anything that writes, sends or deletes.
`chat_tool_results()` only runs the tools that you give it, with the
arguments that their `parameters` describe, and when their types are
right. Otherwise the function does not run, and the model is told why.
The functions should check the rest, such as paths or limits.

The results are sent to Mistral, and so are the messages of errors.

## Answering without running

To refuse a call, or to answer it in another way, give the reply and a
message for each call, with the `id` from `chat_tool_calls()`:

    chat_complete(
      reply,
      list(role = "tool", tool_call_id = id, content = "Not allowed.")
    )

## Examples

``` r
if (FALSE) {
get_weather <- function(city, unit = c("celsius", "fahrenheit")) {
  unit <- match.arg(unit)
  paste("Heavy rain in", city, "and 12 degrees", unit)
}

weather <- tool_function(
  get_weather,
  description = "Current weather in a city",
  parameters = list(city = "Name of the city", unit = "Unit of the temperature")
)
weather

# the same, with a JSON schema
weather <- tool_function(
  get_weather,
  description = "Current weather in a city",
  parameters = r"({
    "type": "object",
    "properties": {
      "city": {"type": "string", "description": "Name of the city"},
      "unit": {"type": "string", "enum": ["celsius", "fahrenheit"]}
    },
    "required": ["city"]
  })"
)

reply <- chat_complete("Do I need an umbrella in Lyon?", tools = weather)
chat_tool_calls(reply)

reply |>
  chat_tool_results(weather) |>
  chat_complete(tools = weather)
}
```
