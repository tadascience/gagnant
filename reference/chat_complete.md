# Ask a model

`chat_complete()` sends a prompt to a model, and returns its reply.
Nothing is remembered between calls: give what the model should know
with the prompt, such as a previous reply or a document.

## Usage

``` r
chat_complete(
  ...,
  system = NULL,
  schema = NULL,
  tools = NULL,
  model = "mistral-small-latest",
  temperature = NULL,
  max_tokens = NULL,
  stream = FALSE,
  options = list()
)
```

## Arguments

- ...:

  \<[`dynamic-dots`](https://rlang.r-lib.org/reference/dyn-dots.html)\>
  The prompt, and its context. See the section below.

- system:

  Instructions for the model: a string. They replace those of a previous
  reply.

- schema:

  A [JSON schema](https://json-schema.org), for a reply with structured
  data: a string of JSON, or the same as an R list. See the section
  below.

- tools:

  Tools that the model can ask for: a result of
  [`tool_function()`](https://tada.science/gagnant/reference/chat_tools.md),
  or a list of them. They do not run by themselves: see
  [`chat_tool_results()`](https://tada.science/gagnant/reference/chat_tools.md).

- model:

  The model to use. See
  [`models()`](https://tada.science/gagnant/reference/models.md).

- temperature:

  Higher values make the reply more random. The API recommends values
  between 0 and 0.7.

- max_tokens:

  Maximum number of tokens in the reply.

- stream:

  Show the reply as it is written? `TRUE` prints the text, and returns
  the result invisibly. A function is called with each new piece of text
  instead. The result is the same as without streaming.

- options:

  A named list of other fields of the request, such as `top_p`, `stop`,
  `random_seed` or `reasoning_effort`. See the [API
  reference](https://docs.mistral.ai/api/endpoint/chat).

## Value

A `gagnant_chat` object: a list with the fields that the API returned.
Use
[`chat_text()`](https://tada.science/gagnant/reference/chat_results.md),
[`chat_data()`](https://tada.science/gagnant/reference/chat_results.md)
and
[`chat_usage()`](https://tada.science/gagnant/reference/chat_results.md)
to work with it.

## Prompt and context

The prompt is the string without a name. It can come first, or after its
context, which makes pipelines possible:

    chat_complete("What are the main findings?", doc)
    doc |> chat_complete("What are the main findings?")

Everything else is context, in any number:

- **A previous reply**, to continue from it. It stands for all of its
  messages.

- **A document**: a result of
  [`ocr()`](https://tada.science/gagnant/reference/ocr.md), a URL, or a
  file from
  [`file_upload()`](https://tada.science/gagnant/reference/files.md).
  The text of an
  [`ocr()`](https://tada.science/gagnant/reference/ocr.md) result is
  sent with a marker around each page, so that the model can say which
  page its answer comes from. Mistral reads URLs and files itself.

- **Earlier messages**, as strings named `user` or `assistant`, or in
  the format of the API: `list(role = "user", content = "Hello")`.

- **Results of tools**, from
  [`chat_tool_results()`](https://tada.science/gagnant/reference/chat_tools.md).
  There is then usually no prompt: the model continues from the results.

- **A list** of any of these.

Earlier messages are sent in the order in which they are given. The
prompt is always sent last, with the documents.

A string that is only a URL is a document. To use one as the prompt,
name it: `prompt = "https://example.com"`.

A reply includes the documents that were sent before it: do not give
them again to continue. They count in the tokens of each call.

## Structured data

With a `schema`, the reply is JSON that follows it, and
[`chat_data()`](https://tada.science/gagnant/reference/chat_results.md)
turns it into R objects. The top level of a schema must be an object.
For a table, use an array of objects inside it.

The schema controls the form of the reply, not whether it is true: a
model can still make up values. Ask for an exact quote with each value,
then look for it in
[`ocr_pages()`](https://tada.science/gagnant/reference/ocr_results.md):
this is more reliable than the page that the model gives.

With both a `schema` and `tools`, the model may repeat its answer, which
then cannot be read. Let the tools run first, and give their results to
`chat_complete()` with the `schema`, but without `tools`.

## Examples

``` r
if (FALSE) { # \dontrun{
reply <- chat_complete("What is the capital of France?")
reply
chat_text(reply)

# continue from the reply: these are the same
chat_complete("And of Italy?", reply)
reply |> chat_complete("And of Italy?")

# give instructions
chat_complete("What is the capital of France?", system = "Answer in one word.")

# ask about a document, then continue
ocr("report.pdf") |>
  chat_complete("What are the main findings? Cite the pages.") |>
  chat_complete("Which of them are new?")

# show the reply as it is written
reply <- chat_complete("Tell me a story.", stream = TRUE)

# extract a table
schema <- r"({
  "type": "object",
  "properties": {
    "people": {
      "type": "array",
      "items": {
        "type": "object",
        "properties": {
          "name": {"type": "string"},
          "page": {"type": "integer"},
          "quote": {"type": "string", "description": "The exact sentence"}
        },
        "required": ["name", "page", "quote"],
        "additionalProperties": false
      }
    }
  },
  "required": ["people"],
  "additionalProperties": false
})"
reply <- doc |> chat_complete("Which people are mentioned?", schema = schema)
chat_data(reply)$people
} # }
```
