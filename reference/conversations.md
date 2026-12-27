# Conversations stored by Mistral

**These functions may stop working.** Mistral says that this part of its
API, which it calls the Agents API, "is about to be deprecated", without
a date. Its replacement is only for Python. For code that has to last,
use
[`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md).

**Experimental**: Mistral also presents it as beta.

With
[`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md),
each call sends everything that was said before. Here Mistral keeps the
conversation, and each call only sends what is new.

- `conversation_start()` starts a conversation, and gets the first
  reply.

- `conversation_append()` continues it.

- `conversation_restart()` goes back to an earlier entry, and continues
  from there in a new conversation. The first one does not change.

- `conversation_history()` lists what was said.

- `conversation_list()` lists the conversations, and
  `conversation_get()` retrieves one, without its replies.

- `conversation_delete()` deletes a conversation.

The functions that read a reply work here too:
[`chat_text()`](https://tada.science/gagnant/reference/chat_results.md),
[`chat_data()`](https://tada.science/gagnant/reference/chat_results.md),
[`chat_usage()`](https://tada.science/gagnant/reference/chat_results.md),
[`chat_tool_calls()`](https://tada.science/gagnant/reference/chat_tools.md)
and
[`chat_tool_results()`](https://tada.science/gagnant/reference/chat_tools.md).

## Usage

``` r
conversation_start(
  ...,
  system = NULL,
  schema = NULL,
  tools = NULL,
  library = NULL,
  model = "mistral-small-latest",
  temperature = NULL,
  max_tokens = NULL,
  stream = FALSE,
  name = NULL,
  options = list()
)

conversation_append(
  conversation,
  ...,
  schema = NULL,
  temperature = NULL,
  max_tokens = NULL,
  stream = FALSE,
  options = list()
)

conversation_restart(
  conversation,
  from,
  ...,
  schema = NULL,
  temperature = NULL,
  max_tokens = NULL,
  stream = FALSE,
  options = list()
)

conversation_history(conversation)

conversation_list(max = Inf)

conversation_get(conversation)

conversation_delete(conversation)
```

## Arguments

- ...:

  \<[`dynamic-dots`](https://rlang.r-lib.org/reference/dyn-dots.html)\>
  The prompt, and its context, as in
  [`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md):
  documents, previous replies and earlier messages. The prompt is
  optional in `conversation_restart()`, and after the results of tools.

- system:

  Instructions for the model: a string.

- schema:

  A [JSON schema](https://json-schema.org), for a reply with structured
  data: a string of JSON, or the same as an R list. See the section
  below.

- tools:

  Tools that the model can use: a result of
  [`tool_function()`](https://tada.science/gagnant/reference/chat_tools.md),
  a tool in the format of the API, or a list of them.

- library:

  A library that the model can search, from
  [`library_create()`](https://tada.science/gagnant/reference/libraries.md),
  or a list of them. Identifiers also work.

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

- name:

  A name for the conversation.

- options:

  A named list with other fields of the request, such as `metadata`.
  Other settings of the model go in `completion_args`, for example
  `options = list(completion_args = list(top_p = 0.5))`.

- conversation:

  A conversation, from one of these functions or from the `conversation`
  column of `conversation_list()`. `conversation_append()` also takes a
  result of
  [`chat_tool_results()`](https://tada.science/gagnant/reference/chat_tools.md).
  The identifier of a conversation works too.

- from:

  The entry to restart from: its identifier, or a value of the `entry`
  column of `conversation_history()`. The new conversation keeps this
  entry and those before it.

- max:

  Maximum number of conversations to list.

## Value

- `conversation_start()`, `conversation_append()`,
  `conversation_restart()` and `conversation_get()`: a
  `gagnant_conversation` object, a list with the fields that the API
  returned. The replies are only those of the last call.

- `conversation_history()`: a tibble with one row per entry, and the
  columns `id`, `type`, `role`, `text`, `created_at` and `entry`, a
  list-column with all the fields.

- `conversation_list()`: a tibble with one row per conversation. The
  `conversation` column holds the `gagnant_conversation` objects.

- `conversation_delete()`: `NULL`, invisibly.

## What the object keeps

A conversation object has the identifier of the conversation, and the
result of the last call. The prompts, the documents and the earlier
replies are at Mistral: `conversation_history()` retrieves them.

**Assign the result** of `conversation_append()`, as in
`conv <- conversation_append(conv, "...")`. Otherwise the conversation
continues at Mistral, but `conv` still has the previous reply.

The identifier is enough to continue in another session:
`conversation_append("conv_123", "...")`.

## What Mistral keeps

**The whole history stays on Mistral's servers**: prompts, the text of
documents, results of tools and replies. Delete it with
`conversation_delete()`. To keep nothing there, use
[`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md),
or `options = list(store = FALSE)` for a conversation that cannot be
continued.

## Tools

The tools and the instructions are set when the conversation starts. As
with
[`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md),
functions from
[`tool_function()`](https://tada.science/gagnant/reference/chat_tools.md)
do not run by themselves:

    conv <- conversation_start("Do I need an umbrella in Lyon?", tools = weather)
    chat_tool_calls(conv)
    conv |> chat_tool_results(weather) |> conversation_append()

Tools that run at Mistral are given in the format of the API, such as
`tools = list(type = "web_search")`. Mistral runs these without asking.

## Examples

``` r
if (FALSE) { # \dontrun{
conv <- conversation_start("Suggest a name for a sailing club in Marseille.")
conv <- conversation_append(conv, "Something shorter?")
chat_text(conv)

# what was said, and another way to continue after the first reply
history <- conversation_history(conv)
other <- conversation_restart(conv, from = history$id[[2]], "In Occitan, please.")

conversation_delete(conv)
conversation_delete(other)
} # }
```
