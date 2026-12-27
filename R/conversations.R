#' Conversations stored by Mistral
#'
#' @description
#' **These functions may stop working.** Mistral says that this part of its API,
#' which it calls the Agents API, "is about to be deprecated", without a date. Its
#' replacement is only for Python. For code that has to last, use
#' [chat_complete()].
#'
#' **Experimental**: Mistral also presents it as beta.
#'
#' With [chat_complete()], each call sends everything that was said before. Here
#' Mistral keeps the conversation, and each call only sends what is new.
#'
#' * `conversation_start()` starts a conversation, and gets the first reply.
#' * `conversation_append()` continues it.
#' * `conversation_restart()` goes back to an earlier entry, and continues from
#'   there in a new conversation. The first one does not change.
#' * `conversation_history()` lists what was said.
#' * `conversation_list()` lists the conversations, and `conversation_get()`
#'   retrieves one, without its replies.
#' * `conversation_delete()` deletes a conversation.
#'
#' The functions that read a reply work here too: [chat_text()], [chat_data()],
#' [chat_usage()], [chat_tool_calls()] and [chat_tool_results()].
#'
#' @section What the object keeps:
#' A conversation object has the identifier of the conversation, and the result
#' of the last call. The prompts, the documents and the earlier replies are at
#' Mistral: `conversation_history()` retrieves them.
#'
#' **Assign the result** of `conversation_append()`, as in
#' `conv <- conversation_append(conv, "...")`. Otherwise the conversation
#' continues at Mistral, but `conv` still has the previous reply.
#'
#' The identifier is enough to continue in another session:
#' `conversation_append("conv_123", "...")`.
#'
#' @section What Mistral keeps:
#' **The whole history stays on Mistral's servers**: prompts, the text of
#' documents, results of tools and replies. Delete it with
#' `conversation_delete()`. To keep nothing there, use [chat_complete()], or
#' `options = list(store = FALSE)` for a conversation that cannot be continued.
#'
#' @section Tools:
#' The tools and the instructions are set when the conversation starts. As with
#' [chat_complete()], functions from [tool_function()] do not run by themselves:
#'
#' ```r
#' conv <- conversation_start("Do I need an umbrella in Lyon?", tools = weather)
#' chat_tool_calls(conv)
#' conv |> chat_tool_results(weather) |> conversation_append()
#' ```
#'
#' Tools that run at Mistral are given in the format of the API, such as
#' `tools = list(type = "web_search")`. Mistral runs these without asking.
#'
#' @param ... <[`dynamic-dots`][rlang::dyn-dots]> The prompt, and its context, as
#'   in [chat_complete()]: documents, previous replies and earlier messages. The
#'   prompt is optional in `conversation_restart()`, and after the results of tools.
#' @param conversation A conversation, from one of these functions or from the
#'   `conversation` column of `conversation_list()`. `conversation_append()` also
#'   takes a result of [chat_tool_results()]. The identifier of a conversation works
#'   too.
#' @param from The entry to restart from: its identifier, or a value of the
#'   `entry` column of `conversation_history()`. The new conversation keeps this
#'   entry and those before it.
#' @param system Instructions for the model: a string.
#' @param tools Tools that the model can use: a result of [tool_function()], a tool
#'   in the format of the API, or a list of them.
#' @param library A library that the model can search, from [library_create()], or
#'   a list of them. Identifiers also work.
#' @param name A name for the conversation.
#' @param options A named list with other fields of the request, such as
#'   `metadata`. Other settings of the model go in `completion_args`, for example
#'   `options = list(completion_args = list(top_p = 0.5))`.
#' @param max Maximum number of conversations to list.
#' @inheritParams chat_complete
#'
#' @return
#' * `conversation_start()`, `conversation_append()`, `conversation_restart()` and
#'   `conversation_get()`: a `gagnant_conversation` object, a list with the fields
#'   that the API returned. The replies are only those of the last call.
#' * `conversation_history()`: a tibble with one row per entry, and the columns
#'   `id`, `type`, `role`, `text`, `created_at` and `entry`, a list-column with
#'   all the fields.
#' * `conversation_list()`: a tibble with one row per conversation. The
#'   `conversation` column holds the `gagnant_conversation` objects.
#' * `conversation_delete()`: `NULL`, invisibly.
#'
#' @name conversations
#' @examples
#' \dontrun{
#' conv <- conversation_start("Suggest a name for a sailing club in Marseille.")
#' conv <- conversation_append(conv, "Something shorter?")
#' chat_text(conv)
#'
#' # what was said, and another way to continue after the first reply
#' history <- conversation_history(conv)
#' other <- conversation_restart(conv, from = history$id[[2]], "In Occitan, please.")
#'
#' conversation_delete(conv)
#' conversation_delete(other)
#' }
NULL

#' @rdname conversations
#' @export
conversation_start <- function(...,
                               system = NULL,
                               schema = NULL,
                               tools = NULL,
                               library = NULL,
                               model = "mistral-small-latest",
                               temperature = NULL,
                               max_tokens = NULL,
                               stream = FALSE,
                               name = NULL,
                               options = list()) {
  if (!is.null(system)) check_string(system)
  if (!is.null(name)) check_string(name)
  check_string(model)

  input <- split_prompt(list2(...))
  messages <- chat_messages(input$prompt, chat_context(input$context), system = system)
  is_system <- vapply(messages, function(m) identical(m$role, "system"), NA)
  instructions <- vapply(messages[is_system], function(m) content_text(m$content), "")

  body <- compact(list(
    model = model,
    inputs = as_entries(messages[!is_system]),
    instructions = if (length(instructions)) paste(instructions, collapse = "\n\n"),
    tools = c(tools_field(tools), library_tool(library)),
    name = name
  ))
  converse(
    list(), body,
    schema = schema, temperature = temperature, max_tokens = max_tokens,
    stream = stream, options = options
  )
}

#' @rdname conversations
#' @export
conversation_append <- function(conversation, ...,
                                schema = NULL,
                                temperature = NULL,
                                max_tokens = NULL,
                                stream = FALSE,
                                options = list()) {
  results <- NULL
  if (inherits(conversation, "gagnant_tool_results")) {
    if (is.null(conversation$conversation)) {
      cli::cli_abort("These results of tools are for {.fn chat_complete}, not for a conversation.")
    }
    results <- list(list(messages = conversation$messages))
    conversation <- conversation$conversation
  }
  id <- conversation_id(conversation)

  dots <- list2(...)
  input <- if (length(results) && length(dots) == 0) list() else split_prompt(dots)
  context <- chat_context(input$context)
  context$messages <- c(results[[1]]$messages, context$messages)
  messages <- chat_messages(input$prompt, context)

  calls <- if (inherits(conversation, "gagnant_conversation")) waiting_calls(conversation)
  is_answer <- vapply(messages, function(m) identical(m$role, "tool"), NA)
  if (length(calls) && !any(is_answer)) {
    abort_waiting(length(calls))
  }

  converse(
    list(id), list(inputs = as_entries(messages)),
    schema = schema, temperature = temperature, max_tokens = max_tokens,
    stream = stream, options = options
  )
}

#' @rdname conversations
#' @export
conversation_restart <- function(conversation, from, ...,
                                 schema = NULL,
                                 temperature = NULL,
                                 max_tokens = NULL,
                                 stream = FALSE,
                                 options = list()) {
  id <- conversation_id(conversation)
  if (is_bare_list(from)) from <- from[["id"]]
  if (!is_string(from) || is.na(from) || !nzchar(from)) {
    cli::cli_abort("{.arg from} must be an entry from {.fn conversation_history}, or its identifier.")
  }

  body <- list(from_entry_id = from)
  dots <- list2(...)
  if (length(dots)) {
    input <- split_prompt(dots)
    body$inputs <- as_entries(chat_messages(input$prompt, chat_context(input$context)))
  }
  converse(
    list(id, "restart"), body,
    schema = schema, temperature = temperature, max_tokens = max_tokens,
    stream = stream, options = options
  )
}

# The common part of the functions that get a reply.
converse <- function(path, body, schema, temperature, max_tokens, stream, options, error_call = caller_env()) {
  streaming <- check_stream(stream, error_call = error_call)
  check_conversation_options(options, error_call = error_call)
  args <- options$completion_args %||% list()
  response_format <- schema_format(schema, args, error_call = error_call)
  schema <- response_format$json_schema$schema

  args <- c(
    compact(list(temperature = temperature, max_tokens = max_tokens, response_format = response_format)),
    args
  )
  body$completion_args <- if (length(args)) args
  body$stream <- if (streaming) TRUE
  body <- c(body, options[setdiff(names(options), "completion_args")])

  req <- req_conversation(!!!path, body = body, error_call = error_call)
  if (!streaming) {
    return(resp_conversation(perform(req, error_call = error_call), schema = schema))
  }
  with_stream(stream, function(on_text) {
    stream_conversation(req, on_text = on_text, schema = schema, error_call = error_call)
  })
}

check_conversation_options <- function(options, error_call = caller_env()) {
  own <- c("model", "inputs", "instructions", "tools", "name", "stream", "from_entry_id")
  check_options(options, own = own, error_call = error_call)
  args <- options$completion_args
  if (!is.null(args)) {
    check_options(args, own = c("temperature", "max_tokens"), arg = "options$completion_args", error_call = error_call)
  }
}

# A request that adds to a conversation must not be sent twice.
req_conversation <- function(..., body = NULL, error_call = caller_env()) {
  req <- req_gagnant("v1", "conversations", ..., repeatable = is.null(body), error_call = error_call)
  if (is.null(body)) req else httr2::req_body_json(req, body)
}

resp_conversation <- function(resp, schema = NULL) {
  new_conversation(httr2::resp_body_json(resp), schema = schema)
}

new_conversation <- function(x, schema = NULL) {
  structure(x, schema = schema, class = "gagnant_conversation")
}

# The field is `conversation_id` in a reply, and `id` in a description.
conversation_id <- function(x, arg = caller_arg(x), error_call = caller_env()) {
  if (inherits(x, "gagnant_conversation")) {
    x <- x[["conversation_id"]] %||% x[["id"]]
  }
  if (!is_string(x) || is.na(x) || !nzchar(x)) {
    cli::cli_abort(
      "{.arg {arg}} must be a conversation from {.fn conversation_start}, or its identifier, not {.obj_type_friendly {x}}.",
      call = error_call
    )
  }
  x
}

# Entries ----------------------------------------------------------------------

# A conversation is made of entries, which are close to the messages of
# chat_complete(). Calls of tools and their results are entries of their own.
as_entries <- function(messages, error_call = caller_env()) {
  entries <- lapply(messages, function(message) {
    switch(
      message$role,
      user = list(message_entry("user", message$content)),
      assistant = {
        text <- content_text(message$content)
        c(
          if (nzchar(text)) list(message_entry("assistant", text)),
          lapply(message$tool_calls, function(call) {
            list(
              object = "entry", type = "function.call", tool_call_id = call$id,
              name = call[["function"]]$name, arguments = call[["function"]]$arguments
            )
          })
        )
      },
      tool = list(list(
        object = "entry", type = "function.result",
        tool_call_id = message$tool_call_id, result = content_text(message$content)
      )),
      system = cli::cli_abort("The instructions can only be set when the conversation starts.", call = error_call),
      cli::cli_abort("A conversation cannot have a message with the role {.val {message$role}}.", call = error_call)
    )
  })
  unlist(entries, recursive = FALSE)
}

message_entry <- function(role, content) {
  list(object = "entry", type = "message.input", role = role, content = content)
}

# The opposite, for the functions that read a reply. The model waits for all the
# calls at once, so they are together, in the last message.
entries_messages <- function(entries) {
  of_type <- function(type) Filter(function(entry) identical(entry$type, type), entries)
  messages <- lapply(of_type("message.output"), function(entry) {
    list(role = "assistant", content = entry$content)
  })
  calls <- lapply(of_type("function.call"), function(entry) {
    list(id = entry$tool_call_id, `function` = list(name = entry$name, arguments = entry$arguments))
  })
  c(messages, if (length(calls)) list(list(role = "assistant", content = "", tool_calls = calls)))
}

# Streaming --------------------------------------------------------------------

stream_conversation <- function(req, on_text, schema = NULL, error_call = caller_env()) {
  reply <- list(object = "conversation.response")
  outputs <- list()
  complete <- FALSE

  perform_stream(req, error_call = error_call, function(event) {
    type <- event$type %||% ""
    if (type == "conversation.response.started") {
      reply$conversation_id <<- event$conversation_id
    } else if (type == "conversation.response.done") {
      reply$usage <<- event$usage
      complete <<- TRUE
    } else {
      outputs <<- add_event(outputs, event)
      text <- if (type == "message.output.delta") content_text(event$content) else ""
      if (nzchar(text)) on_text(text)
    }
  })

  if (!complete) warn_incomplete()
  reply$outputs <- lapply(unname(outputs), function(entry) {
    if (!is.null(entry$content)) entry$content <- join_content(entry$content)
    entry
  })
  new_conversation(reply, schema = schema)
}

# The events of an entry have its identifier. Content and arguments come in
# pieces, and the other fields are complete.
add_event <- function(outputs, event) {
  key <- as.character(event$id %||% event$output_index %||% length(outputs))
  type <- sub("[.](started|delta|done)$", "", event$type %||% "unknown")
  entry <- outputs[[key]] %||% list(object = "entry", type = type)

  content <- event$content
  if (!is.null(content)) {
    entry$content <- c(entry$content, if (is_string(content)) list(content) else content)
  }
  if (is_string(event$arguments)) {
    entry$arguments <- paste0(entry$arguments, event$arguments)
  }
  rest <- compact(event[setdiff(names(event), c("type", "content", "arguments", "output_index", "content_index"))])
  entry[names(rest)] <- rest
  outputs[[key]] <- entry
  outputs
}

# History and management -------------------------------------------------------

#' @rdname conversations
#' @export
conversation_history <- function(conversation) {
  req <- req_conversation(conversation_id(conversation), "history")
  tibble_entries(httr2::resp_body_json(perform(req))$entries)
}

tibble_entries <- function(entries) {
  text <- vapply(entries, function(entry) {
    if (!is.null(entry$content)) content_text(entry$content) else entry$result %||% NA_character_
  }, "")
  tibble(
    id = field(entries, "id"),
    type = field(entries, "type"),
    role = field(entries, "role"),
    text = text,
    created_at = as_iso_time(field(entries, "created_at")),
    entry = entries %||% list()
  )
}

#' @rdname conversations
#' @export
conversation_list <- function(max = Inf) {
  check_max(max)
  page_size <- min(100, ceiling(max))
  conversations <- list()
  page <- 0

  repeat {
    req <- req_query(req_conversation(), page = page, page_size = page_size)
    new <- httr2::resp_body_json(perform(req))
    conversations <- c(conversations, new)
    page <- page + 1
    if (length(new) < page_size || length(conversations) >= max) break
  }

  conversations <- utils::head(conversations, max)
  tibble(
    id = field(conversations, "id"),
    name = field(conversations, "name"),
    model = field(conversations, "model"),
    agent_id = field(conversations, "agent_id"),
    created_at = as_iso_time(field(conversations, "created_at")),
    updated_at = as_iso_time(field(conversations, "updated_at")),
    conversation = lapply(conversations, new_conversation)
  )
}

#' @rdname conversations
#' @export
conversation_get <- function(conversation) {
  resp_conversation(perform(req_conversation(conversation_id(conversation))))
}

#' @rdname conversations
#' @export
conversation_delete <- function(conversation) {
  req <- req_conversation(conversation_id(conversation))
  perform(httr2::req_method(req, "DELETE"))
  invisible(NULL)
}

#' @export
print.gagnant_conversation <- function(x, ...) {
  tokens <- chat_usage(x)$total_tokens
  cat("<gagnant_conversation> ", conversation_id(x), if (!is.na(tokens)) paste0(", ", plural(tokens, "token")), "\n", sep = "")
  for (name in intersect(c("name", "model", "agent_id"), names(x))) {
    if (is_string(x[[name]])) cat(name, ": ", x[[name]], "\n", sep = "")
  }
  text <- chat_text(x)
  if (nzchar(text)) cat(text, "\n", sep = "")
  print_calls(waiting_calls(x))
  invisible(x)
}
