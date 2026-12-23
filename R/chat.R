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
#' @param system Instructions for the model: a string. They replace those of a
#'   previous reply.
#' @param model The model to use. See [models()].
#' @param temperature Higher values make the reply more random. The API
#'   recommends values between 0 and 0.7.
#' @param max_tokens Maximum number of tokens in the reply.
#' @param options A named list of other fields of the request, such as `top_p`,
#'   `stop`, `random_seed` or `reasoning_effort`. See the
#'   [API reference](https://docs.mistral.ai/api/endpoint/chat).
#'
#' @return A `gagnant_chat` object: a list with the fields that the API
#'   returned. Use [chat_text()] and [chat_usage()] to work with it.
#' @export
#' @examplesIf FALSE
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
chat_complete <- function(...,
                          system = NULL,
                          model = "mistral-small-latest",
                          temperature = NULL,
                          max_tokens = NULL,
                          options = list()) {
  input <- split_prompt(list2(...))
  if (!is.null(system)) check_string(system)
  check_options(options)

  messages <- chat_messages(input$prompt, chat_context(input$context), system = system)
  options <- c(compact(list(temperature = temperature, max_tokens = max_tokens)), options)

  req <- req_chat(messages, model = model, options = options)
  resp_chat(perform(req), messages = messages)
}

req_chat <- function(messages, model, options = list(), error_call = caller_env()) {
  check_string(model, error_call = error_call)
  req <- req_gagnant("v1", "chat", "completions", error_call = error_call)
  httr2::req_body_json(req, c(list(model = model, messages = messages), options))
}

resp_chat <- function(resp, messages = list()) {
  structure(httr2::resp_body_json(resp), messages = messages, class = "gagnant_chat")
}

check_options <- function(options, error_call = caller_env()) {
  if (!is_bare_list(options) || (length(options) > 0 && !is_named(options))) {
    cli::cli_abort("{.arg options} must be a named list.", call = error_call)
  }
  own <- intersect(names(options), c("model", "messages", "temperature", "max_tokens"))
  if (length(own)) {
    cli::cli_abort("{.arg options} cannot set {.field {own}}: use the arguments.", call = error_call)
  }
  if ("stream" %in% names(options)) {
    cli::cli_abort("{.fn chat_complete} does not support streaming yet.", call = error_call)
  }
}

# Messages ---------------------------------------------------------------------

# The prompt is the only string without a name, unless it is named `prompt`.
split_prompt <- function(x, error_call = caller_env()) {
  unnamed <- names2(x) == "" & vapply(x, function(item) is_string(item) && !is_url(item), NA)
  is_prompt <- names2(x) == "prompt" | unnamed

  if (sum(is_prompt) == 0) {
    cli::cli_abort(
      c("There is no prompt.", i = "Give what to ask as a string: {.code chat_complete(\"Hello\")}."),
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

chat_messages <- function(prompt, context = list(), system = NULL) {
  messages <- context$messages
  if (!is.null(system)) {
    messages <- Filter(function(m) !identical(m$role, "system"), messages)
    messages <- c(list(list(role = "system", content = system)), messages)
  }
  content <- prompt
  if (length(context$documents)) {
    content <- c(context$documents, list(text_chunk(prompt)))
  }
  c(messages, list(list(role = "user", content = content)))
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

ocr_text_chunk <- function(x) {
  source <- gsub("\"", "'", attr(x, "source") %||% "unknown", fixed = TRUE)
  text_chunk(paste0(
    "<document source=\"", source, "\">\n",
    ocr_markdown(x, page_markers = TRUE),
    "\n</document>"
  ))
}

text_chunk <- function(text) {
  list(type = "text", text = text)
}

# Results ----------------------------------------------------------------------

#' Work with the reply of a model
#'
#' * `chat_text()` gives the text of the reply, without the reasoning that some
#'   models return.
#' * `chat_usage()` gives the number of tokens used.
#'
#' @param x A result of [chat_complete()].
#'
#' @return
#' * `chat_text()`: a string, or one string per reply when several were asked
#'   for with `n`. It is empty when the model only calls tools.
#' * `chat_usage()`: a tibble with one row, and the columns `model`,
#'   `prompt_tokens`, `completion_tokens` and `total_tokens`.
#' @name chat_results
#' @examplesIf FALSE
#' reply <- chat_complete("What is the capital of France?")
#' chat_text(reply)
#' chat_usage(reply)
NULL

#' @rdname chat_results
#' @export
chat_text <- function(x) {
  check_chat(x)
  vapply(x$choices, function(choice) {
    messages <- choice_messages(choice)
    messages <- Filter(function(m) (m$role %||% "assistant") == "assistant", messages)
    paste(vapply(messages, function(m) content_text(m$content), ""), collapse = "")
  }, "")
}

#' @rdname chat_results
#' @export
chat_usage <- function(x) {
  check_chat(x)
  usage <- list(x$usage)
  tibble(
    model = x$model %||% NA_character_,
    prompt_tokens = field(usage, "prompt_tokens", integer()),
    completion_tokens = field(usage, "completion_tokens", integer()),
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
  if (!inherits(x, "gagnant_chat")) {
    cli::cli_abort(
      "{.arg {arg}} must be a result of {.fn chat_complete}, not {.obj_type_friendly {x}}.",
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
    calls <- sum(lengths(lapply(choice_messages(choice), `[[`, "tool_calls")))
    if (calls > 0) cat("(", plural(calls, "tool call"), ")\n", sep = "")
    if (isTRUE(choice$finish_reason %in% c("length", "model_length", "error"))) {
      cat("(incomplete: ", choice$finish_reason, ")\n", sep = "")
    }
  }
  invisible(x)
}
