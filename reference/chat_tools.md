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

  The arguments of the function, as a [JSON
  schema](https://json-schema.org) of type object: a string of JSON, or
  the same as an R list. `NULL` for a function without arguments.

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

## Safety

The model chooses the arguments, and what it has read can influence it,
such as instructions hidden in a document. Look at `chat_tool_calls()`
before running anything that writes, sends or deletes.
`chat_tool_results()` only runs the tools that you give it, with the
arguments that their `parameters` describe. The functions should check
the values.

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
get_weather <- function(city) paste("Heavy rain in", city)

weather <- tool_function(
  get_weather,
  description = "Current weather in a city",
  parameters = r"({
    "type": "object",
    "properties": {"city": {"type": "string"}},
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
