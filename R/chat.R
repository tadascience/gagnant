#' Ask a model
#'
#' `chat_complete()` sends a prompt to a model, and returns its reply. Nothing
#' is remembered between calls: give what the model should know with the
#' prompt, such as a previous reply or a document.
#'
#' @section Prompt and context:
#' The prompt is the string without a name. It can come first, or after its
#' context, which makes pipelines possible:
#'
#' ```r
#' chat_complete("What are the main findings?", doc)
#' doc |> chat_complete("What are the main findings?")
#' ```
#'
#' Everything else is context, in any number:
#'
#' * **A previous reply**, to continue from it. It stands for all of its
#'   messages.
#' * **A document**: a result of [ocr()], a URL, or a file from
#'   [file_upload()]. The text of an [ocr()] result is sent with a marker
#'   around each page, so that the model can say which page its answer comes
#'   from. Mistral reads URLs and files itself.
#' * **Earlier messages**, as strings named `user` or `assistant`, or in the
#'   format of the API: `list(role = "user", content = "Hello")`.
#' * **Results of tools**, from [chat_tool_results()]. There is then usually no
#'   prompt: the model continues from the results.
#' * **A list** of any of these.
#'
#' Earlier messages are sent in the order in which they are given. The prompt is
#' always sent last, with the documents.
#'
#' A string that is only a URL is a document. To use one as the prompt, name it:
#' `prompt = "https://example.com"`.
#'
#' A reply includes the documents that were sent before it: do not give them
#' again to continue. They count in the tokens of each call.
#'
#' @param ... <[`dynamic-dots`][rlang::dyn-dots]> The prompt, and its context.
#'   See the section below.
#' @section Structured data:
#' With a `schema`, the reply is JSON that follows it, and [chat_data()] turns it
#' into R objects. The top level of a schema must be an object. For a table, use
#' an array of objects inside it.
#'
#' The schema controls the form of the reply, not whether it is true: a model can
#' still make up values. Ask for an exact quote with each value, then look for it
#' in [ocr_pages()]: this is more reliable than the page that the model gives.
#'
#' With both a `schema` and `tools`, the model may repeat its answer, which then
#' cannot be read. Let the tools run first, and give their results to
#' `chat_complete()` with the `schema`, but without `tools`.
#'
#' @param system Instructions for the model: a string. They replace those of a
#'   previous reply.
#' @param schema A [JSON schema](https://json-schema.org), for a reply with
#'   structured data: a string of JSON, or the same as an R list. See the section
#'   below.
#' @param tools Tools that the model can ask for: a result of [tool_function()], or a
#'   list of them. They do not run by themselves: see [chat_tool_results()].
#' @param model The model to use. See [models()].
#' @param temperature Higher values make the reply more random. The API
#'   recommends values between 0 and 0.7.
#' @param max_tokens Maximum number of tokens in the reply.
#' @param stream Show the reply as it is written? `TRUE` prints the text, and
#'   returns the result invisibly. A function is called with each new piece of
#'   text instead. The result is the same as without streaming.
#' @param options A named list of other fields of the request, such as `top_p`,
#'   `stop`, `random_seed` or `reasoning_effort`. See the
#'   [API reference](https://docs.mistral.ai/api/endpoint/chat).
#'
#' @return A `gagnant_chat` object: a list with the fields that the API
#'   returned. Use [chat_text()], [chat_data()] and [chat_usage()] to work with
#'   it.
#' @export
#' @examples
#' \dontrun{
#' reply <- chat_complete("What is the capital of France?")
#' reply
#' chat_text(reply)
#'
#' # continue from the reply: these are the same
#' chat_complete("And of Italy?", reply)
#' reply |> chat_complete("And of Italy?")
#'
#' # give instructions
#' chat_complete("What is the capital of France?", system = "Answer in one word.")
#'
#' # ask about a document, then continue
#' ocr("report.pdf") |>
#'   chat_complete("What are the main findings? Cite the pages.") |>
#'   chat_complete("Which of them are new?")
#'
#' # show the reply as it is written
#' reply <- chat_complete("Tell me a story.", stream = TRUE)
#'
#' # extract a table
#' schema <- r"({
#'   "type": "object",
#'   "properties": {
#'     "people": {
#'       "type": "array",
#'       "items": {
#'         "type": "object",
#'         "properties": {
#'           "name": {"type": "string"},
#'           "page": {"type": "integer"},
#'           "quote": {"type": "string", "description": "The exact sentence"}
#'         },
#'         "required": ["name", "page", "quote"],
#'         "additionalProperties": false
#'       }
#'     }
#'   },
#'   "required": ["people"],
#'   "additionalProperties": false
#' })"
#' reply <- doc |> chat_complete("Which people are mentioned?", schema = schema)
#' chat_data(reply)$people
#' }
chat_complete <- function(...,
                          system = NULL,
                          schema = NULL,
                          tools = NULL,
                          model = "mistral-small-latest",
                          temperature = NULL,
                          max_tokens = NULL,
                          stream = FALSE,
                          options = list()) {
  input <- split_prompt(list2(...))
  if (!is.null(system)) check_string(system)
  check_options(options)
  streaming <- check_stream(stream)
  if (streaming && !is.null(options$n) && options$n > 1) {
    cli::cli_abort("{.arg stream} can only show one reply: do not use {.code options$n}.")
  }

  messages <- chat_messages(input$prompt, chat_context(input$context), system = system)
  response_format <- schema_format(schema, options)
  schema <- response_format$json_schema$schema
  options <- c(
    compact(list(
      temperature = temperature,
      max_tokens = max_tokens,
      response_format = response_format,
      tools = tools_field(tools)
    )),
    options
  )

  if (streaming) options$stream <- TRUE
  req <- req_chat(messages, model = model, options = options)
  if (!streaming) {
    return(resp_chat(perform(req), messages = messages, schema = schema))
  }
  call <- current_env()
  with_stream(stream, function(on_text) {
    stream_chat(req, messages, on_text = on_text, schema = schema, error_call = call)
  })
}

req_chat <- function(messages, model, options = list(), error_call = caller_env()) {
  check_string(model, error_call = error_call)
  req <- req_gagnant("v1", "chat", "completions", error_call = error_call)
  httr2::req_body_json(req, c(list(model = model, messages = messages), options))
}

resp_chat <- function(resp, messages = list(), schema = NULL) {
  new_chat(httr2::resp_body_json(resp), messages, schema = schema)
}

# The schema is kept for chat_data().
new_chat <- function(x, messages = list(), schema = NULL) {
  structure(x, messages = messages, schema = schema, class = "gagnant_chat")
}

check_options <- function(options, own = c("model", "messages", "temperature", "max_tokens", "stream", "tools"),
                          arg = "options", error_call = caller_env()) {
  if (!is_bare_list(options) || (length(options) > 0 && !is_named(options))) {
    cli::cli_abort("{.arg {arg}} must be a named list.", call = error_call)
  }
  own <- intersect(names(options), own)
  if (length(own)) {
    cli::cli_abort("{.arg {arg}} cannot set {.field {own}}: use the arguments.", call = error_call)
  }
}

# Structured data --------------------------------------------------------------

# `strict` is not the default of the API, but without it the schema is only a
# suggestion.
schema_format <- function(schema, options = list(), error_call = caller_env()) {
  if (is.null(schema)) {
    return(NULL)
  }
  schema <- check_schema(
    schema, "schema",
    hint = "To get a table, put an array of objects in one of its properties.",
    error_call = error_call
  )
  if ("response_format" %in% names(options)) {
    cli::cli_abort(
      "Use either {.arg schema} or {.code options$response_format}, not both.",
      call = error_call
    )
  }
  list(
    type = "json_schema",
    json_schema = list(name = "reply", schema = schema, strict = TRUE)
  )
}

# Takes a schema as JSON or as a list, and returns the list to send.
check_schema <- function(x, arg, hint = NULL, error_call = caller_env()) {
  if (is_string(x)) {
    x <- parse_schema(x, arg = arg, error_call = error_call)
  }
  if (!is_bare_list(x) || !is_named(x)) {
    cli::cli_abort(
      "{.arg {arg}} must be a JSON schema, as a string or a named list.",
      call = error_call
    )
  }
  if (!identical(x[["type"]], "object")) {
    cli::cli_abort(
      c("The top level of {.arg {arg}} must have {.code type = \"object\"}.", i = hint),
      call = error_call
    )
  }
  as_schema(x)
}

# parse_json() and not fromJSON(), which opens strings that are URLs or paths.
parse_schema <- function(x, arg, error_call = caller_env()) {
  tryCatch(
    jsonlite::parse_json(x),
    error = function(cnd) {
      reason <- conditionMessage(cnd)
      cli::cli_abort(
        c("{.arg {arg}} is not valid JSON.", x = "{reason}"),
        call = error_call
      )
    }
  )
}

# JSON schemas have fields that are always arrays or objects, but R vectors of
# length 1 become single values, and empty lists become arrays.
as_schema <- function(x) {
  if (!is.list(x)) {
    return(x)
  }
  for (name in intersect(names(x), c("required", "enum", "examples"))) {
    # a list here is already an array, or a property that has this name
    if (!is.list(x[[name]])) x[[name]] <- as.list(x[[name]])
  }
  if (is.list(x[["properties"]]) && length(x[["properties"]]) == 0) {
    x[["properties"]] <- set_names(list(), character())
  }
  lapply(x, as_schema)
}

# Messages ---------------------------------------------------------------------

# The prompt is the only string without a name, unless it is named `prompt`.
split_prompt <- function(x, error_call = caller_env()) {
  unnamed <- names2(x) == "" & vapply(x, function(item) is_string(item) && !is_url(item), NA)
  is_prompt <- names2(x) == "prompt" | unnamed

  if (sum(is_prompt) == 0 && length(x) && ends_with_tool(x[[length(x)]])) {
    return(list(prompt = NULL, context = x))
  }
  if (sum(is_prompt) == 0) {
    cli::cli_abort(
      c("There is no prompt.", i = "Give what to ask as a string."),
      call = error_call
    )
  }
  if (sum(is_prompt) > 1) {
    strings <- Filter(is_string, x[is_prompt])
    path <- Find(function(string) !is.na(string) && file.exists(string), strings)
    cli::cli_abort(
      c(
        "There must be one prompt, not {sum(is_prompt)}.",
        i = if (is.null(path)) {
          "Name earlier messages {.arg user} or {.arg assistant}."
        } else {
          "To use a local file, read it first with {.code ocr(\"{path}\")}."
        }
      ),
      call = error_call
    )
  }

  prompt <- x[[which(is_prompt)]]
  check_string(prompt, error_call = error_call)
  list(prompt = prompt, context = x[!is_prompt])
}

# After the results of tools, the model can continue without a prompt.
ends_with_tool <- function(x) {
  inherits(x, "gagnant_tool_results") ||
    (is_bare_list(x) && identical(x[["role"]], "tool")) ||
    (is_bare_list(x) && is.null(x[["role"]]) && length(x) > 0 && ends_with_tool(x[[length(x)]]))
}

chat_messages <- function(prompt, context = list(), system = NULL, error_call = caller_env()) {
  messages <- context$messages
  calls <- pending_calls(messages)
  if (length(calls)) {
    abort_waiting(length(calls), error_call = error_call)
  }
  if (!is.null(system)) {
    messages <- Filter(function(m) !identical(m$role, "system"), messages)
    messages <- c(list(list(role = "system", content = system)), messages)
  }
  if (is.null(prompt)) {
    if (length(context$documents)) {
      cli::cli_abort("A document needs a prompt.", call = error_call)
    }
    return(messages)
  }
  content <- prompt
  if (length(context$documents)) {
    content <- c(context$documents, list(text_chunk(prompt)))
  }
  c(messages, list(list(role = "user", content = content)))
}

abort_waiting <- function(n, error_call = caller_env()) {
  cli::cli_abort(
    c(
      "The model waits for the results of {n} tool call{?s}.",
      i = "Use {.fn chat_tool_results}, or answer without running anything: see {.help chat_tool_results}."
    ),
    call = error_call
  )
}

# Sorts the context into messages, and documents to send with the prompt.
chat_context <- function(x, error_call = caller_env()) {
  out <- list(messages = list(), documents = list())
  for (i in seq_along(x)) {
    item <- context_item(x[[i]], names2(x)[[i]], error_call = error_call)
    out$messages <- c(out$messages, item$messages)
    out$documents <- c(out$documents, item$documents)
  }
  out
}

context_item <- function(x, name = "", error_call = caller_env()) {
  if (nzchar(name)) {
    if (!name %in% c("user", "assistant")) {
      cli::cli_abort(
        c(
          "Unknown argument {.arg {name}}.",
          i = "Earlier messages are named {.arg user} or {.arg assistant}.",
          i = "Other fields of the request go in {.arg options}."
        ),
        call = error_call
      )
    }
    check_string(x, arg = name, error_call = error_call)
    return(list(messages = list(list(role = name, content = x))))
  }

  if (inherits(x, "gagnant_chat")) {
    return(list(messages = chat_history(x, error_call = error_call)))
  }
  if (inherits(x, "gagnant_conversation") || (inherits(x, "gagnant_tool_results") && !is.null(x$conversation))) {
    cli::cli_abort("Mistral has the messages of this conversation: continue it with {.fn conversation_append}.", call = error_call)
  }
  if (inherits(x, "gagnant_tool_results")) {
    return(list(messages = x$messages))
  }
  if (inherits(x, "gagnant_ocr")) {
    return(list(documents = list(ocr_text_chunk(x))))
  }
  if (inherits(x, "gagnant_file")) {
    return(list(documents = list(ocr_file_chunk(x))))
  }
  if (is_string(x) && is_url(x)) {
    return(list(documents = list(ocr_url_chunk(x))))
  }
  if (is_bare_list(x)) {
    if (is_string(x[["role"]])) {
      return(list(messages = list(x)))
    }
    return(chat_context(x, error_call = error_call))
  }

  cli::cli_abort(
    c(
      "The context of a prompt is made of previous replies, documents and earlier messages, not {.obj_type_friendly {x}}.",
      i = if (is_string(x)) "In a list, name messages {.arg user} or {.arg assistant}."
    ),
    call = error_call
  )
}

chat_history <- function(x, error_call = caller_env()) {
  if (length(x$choices) != 1) {
    cli::cli_abort(
      "Cannot continue from a result with {length(x$choices)} replies: only one is possible.",
      call = error_call
    )
  }
  c(attr(x, "messages"), choice_messages(x$choices[[1]]))
}

# Usually one `message`, but several `messages` when Mistral ran a tool.
choice_messages <- function(choice) {
  # [[, because $ would match `messages` when asked for `message`
  message <- choice[["message"]]
  if (is.null(message)) choice[["messages"]] %||% list() else list(message)
}

# One list of messages per reply. A conversation has one reply.
reply_messages <- function(x) {
  if (inherits(x, "gagnant_conversation")) {
    return(list(entries_messages(x$outputs)))
  }
  lapply(x$choices, choice_messages)
}

ocr_text_chunk <- function(x) {
  text_chunk(ocr_document_text(x, attr(x, "source") %||% "unknown"))
}

ocr_document_text <- function(x, source, pages = NULL) {
  if (!is.null(pages)) {
    x$pages <- x$pages[match(pages, page_number(x$pages))]
  }
  paste0(
    "<document source=\"", gsub("\"", "'", source, fixed = TRUE), "\">\n",
    ocr_markdown(x, page_markers = TRUE),
    "\n</document>"
  )
}

text_chunk <- function(text) {
  list(type = "text", text = text)
}

# Results ----------------------------------------------------------------------

#' Work with the reply of a model
#'
#' * `chat_text()` gives the text of the reply, without the reasoning that some
#'   models return.
#' * `chat_data()` gives the data of a reply to a prompt with a `schema`.
#' * `chat_sources()` gives the documents and web pages that the reply refers to,
#'   when a tool that runs at Mistral found them, such as the search of a library.
#' * `chat_usage()` gives the number of tokens used.
#'
#' @param x A result of [chat_complete()], or a conversation from
#'   [conversation_start()].
#'
#' @return
#' * `chat_text()`: a string, or one string per reply when several were asked
#'   for with `n`. It is empty when the model only calls tools.
#' * `chat_data()`: a list. In it, arrays of objects are tibbles, and other arrays
#'   are vectors when their values have the same type. An empty array has the
#'   columns, or the type, that the `schema` describes: a table without rows is
#'   still a tibble.
#' * `chat_sources()`: a tibble with one row per source, and the columns `title`,
#'   `url`, `description` and `tool`. It has no rows when the reply does not refer
#'   to any source, which does not mean that the model did not use one. For a
#'   library, `url` is not a web address but the `id` of the document in
#'   [library_documents()].
#' * `chat_usage()`: a tibble with one row, and the columns `model`,
#'   `prompt_tokens`, `completion_tokens`, `connector_tokens` and `total_tokens`.
#'   `connector_tokens` are those of the tools that run at Mistral.
#' @name chat_results
#' @examples
#' \dontrun{
#' reply <- chat_complete("What is the capital of France?")
#' chat_text(reply)
#' chat_usage(reply)
#' }
NULL

#' @rdname chat_results
#' @export
chat_text <- function(x) {
  check_chat(x)
  vapply(reply_messages(x), function(messages) {
    messages <- Filter(function(m) (m$role %||% "assistant") == "assistant", messages)
    paste(vapply(messages, function(m) content_text(m$content), ""), collapse = "")
  }, "")
}

#' @rdname chat_results
#' @export
chat_data <- function(x) {
  check_chat(x)
  text <- chat_text(x)
  if (length(text) != 1) {
    cli::cli_abort("{.fn chat_data} needs a result with one reply, not {length(text)}.")
  }

  # not fromJSON(), which would open a reply that is a URL or a path
  data <- tryCatch(jsonlite::parse_json(text, simplifyVector = TRUE), error = function(cnd) NULL)
  if (!is.list(data)) {
    reason <- x$choices[[1]]$finish_reason
    cli::cli_abort(
      c(
        "The reply is not structured data.",
        i = if (isTRUE(reason %in% c("length", "model_length"))) {
          "It was cut before the end: increase {.arg max_tokens}, or look for repetitions with {.fn chat_text}."
        } else if (!is.null(attr(x, "schema"))) {
          "See the text with {.fn chat_text}. With {.arg tools}, ask for the data in a separate call, without them."
        } else {
          "Use the {.arg schema} argument of {.fn chat_complete}."
        }
      ),
      class = c("gagnant_error_no_data", "gagnant_error")
    )
  }
  as_tibbles(data, attr(x, "schema"))
}

# Follows the schema along with the data, because an empty array says nothing
# about what it would contain.
as_tibbles <- function(x, schema = NULL) {
  if (!is.list(x)) {
    return(x)
  }
  schema <- main_schema(schema)
  is_array <- identical(schema$type, "array")
  # an empty object has names, even if there are none
  if (is_array && length(x) == 0 && (is.data.frame(x) || is.null(names(x)))) {
    return(empty_array(schema$items))
  }

  if (is.data.frame(x)) {
    if (is_array) schema <- main_schema(schema$items)
    x[] <- lapply(set_names(names(x)), function(name) {
      column <- x[[name]]
      property <- schema$properties[[name]]
      # a list has one value per row, and a data frame has one object per row
      if (is_bare_list(column)) lapply(column, as_tibbles, property) else as_tibbles(column, property)
    })
    return(tibble::as_tibble(x))
  }
  x[] <- lapply(seq_along(x), function(i) {
    as_tibbles(x[[i]], if (is.null(names(x))) schema$items else schema$properties[[names(x)[[i]]]])
  })
  x
}

# The type, items and properties of a schema, when there is only one type besides
# null. Otherwise they are NULL.
main_schema <- function(schema) {
  if (!is.list(schema)) {
    return(NULL)
  }
  either <- schema[["anyOf"]] %||% schema[["oneOf"]]
  if (!is.null(either)) {
    either <- Filter(function(s) !is.list(s) || !identical(s[["type"]], "null"), either)
    return(if (length(either) == 1) main_schema(either[[1]]))
  }

  type <- setdiff(unlist(schema[["type"]]), "null")
  if (length(type) == 0 && length(schema[["enum"]]) && all(vapply(schema[["enum"]], is_string, NA))) {
    type <- "string"
  }
  list(
    type = if (length(type) == 1) type,
    items = schema[["items"]],
    properties = schema[["properties"]]
  )
}

empty_array <- function(items) {
  items <- main_schema(items)
  if (identical(items$type, "object")) {
    columns <- lapply(items$properties, function(property) {
      # without a known type, logical() can be combined with any other
      if (identical(main_schema(property)$type, "object")) {
        empty_array(property)
      } else {
        empty_vector(main_schema(property)$type, default = logical())
      }
    })
    return(tibble::new_tibble(columns, nrow = 0))
  }
  empty_vector(items$type, default = list())
}

empty_vector <- function(type, default) {
  switch(
    type %||% "",
    string = character(),
    integer = integer(),
    number = double(),
    boolean = logical(),
    array = list(),
    default
  )
}

#' @rdname chat_results
#' @export
chat_sources <- function(x) {
  check_chat(x)
  messages <- unlist(reply_messages(x), recursive = FALSE)
  chunks <- unlist(lapply(messages, function(m) if (is.list(m$content)) m$content), recursive = FALSE)
  sources <- Filter(function(chunk) is.list(chunk) && identical(chunk$type, "tool_reference"), chunks)
  unique(tibble(
    title = field(sources, "title"),
    url = field(sources, "url"),
    description = field(sources, "description"),
    tool = field(sources, "tool")
  ))
}

#' @rdname chat_results
#' @export
chat_usage <- function(x) {
  check_chat(x)
  usage <- list(x$usage)
  models <- c(list(x), x$outputs)
  tibble(
    model = c(stats::na.omit(field(models, "model")), NA_character_)[[1]],
    prompt_tokens = field(usage, "prompt_tokens", integer()),
    completion_tokens = field(usage, "completion_tokens", integer()),
    # only returned when there are some
    connector_tokens = if (is.null(x$usage)) NA_integer_ else as.integer(x$usage$connector_tokens %||% 0L),
    total_tokens = field(usage, "total_tokens", integer())
  )
}

# The content is a string, or a list of chunks of several types.
content_text <- function(content) {
  if (is.null(content)) {
    return("")
  }
  if (is_string(content)) {
    return(content)
  }
  texts <- lapply(content, function(chunk) {
    if (is_string(chunk)) chunk else if (identical(chunk$type, "text")) chunk$text
  })
  paste(unlist(texts), collapse = "")
}

check_chat <- function(x, arg = caller_arg(x), error_call = caller_env()) {
  if (!inherits(x, c("gagnant_chat", "gagnant_conversation"))) {
    cli::cli_abort(
      "{.arg {arg}} must be a result of {.fn chat_complete}, or a conversation, not {.obj_type_friendly {x}}.",
      call = error_call
    )
  }
}

#' @export
print.gagnant_chat <- function(x, ...) {
  tokens <- chat_usage(x)$total_tokens
  cat("<gagnant_chat> ", x$model, if (!is.na(tokens)) paste0(", ", plural(tokens, "token")), "\n", sep = "")

  texts <- chat_text(x)
  for (i in seq_along(texts)) {
    if (length(texts) > 1) cat("\n[", i, "]\n", sep = "")
    if (nzchar(texts[[i]])) cat(texts[[i]], "\n", sep = "")

    choice <- x$choices[[i]]
    print_calls(pending_calls(choice_messages(choice)))
    if (isTRUE(choice$finish_reason %in% c("length", "model_length", "error"))) {
      cat("(incomplete: ", choice$finish_reason, ")\n", sep = "")
    }
  }
  invisible(x)
}

print_calls <- function(calls) {
  for (call in calls) {
    arguments <- call[["function"]]$arguments
    if (!is_string(arguments)) arguments <- jsonlite::toJSON(arguments, auto_unbox = TRUE)
    cat("(asks for ", call[["function"]]$name, " ", arguments, ")\n", sep = "")
  }
}
