#' Ask a model
#'
#' `chat_complete()` sends messages to a model, and returns its reply. Nothing
#' is remembered between calls: to continue, give the previous reply back.
#'
#' @section Messages:
#' `messages` is one of these, or a list that combines them:
#'
#' * A string: a message from the user.
#' * A named string, where the name is the role: `"system"`, `"user"` or
#'   `"assistant"`.
#' * A message in the format of the API, such as
#'   `list(role = "user", content = "Hello")`.
#' * A previous result of `chat_complete()`, which stands for all of its
#'   messages and the reply.
#'
#' @section Documents:
#' Documents are added to the last message, which must come from the user. They
#' can be:
#'
#' * A result of [ocr()]. Its text is sent, with a marker around each page, so
#'   that the model can say which page its answer comes from. This is the best
#'   choice when you want to check what the model has read.
#' * A URL, or a file from [file_upload()]. Mistral reads the document itself.
#'
#' Documents stay in the messages, so they are sent again, and count in the
#' tokens again, each time you continue from the reply.
#'
#' @param messages What to send. See the section below.
#' @param ... Other fields of the request, by name, such as `top_p`, `stop`,
#'   `random_seed` or `reasoning_effort`. See the
#'   [API reference](https://docs.mistral.ai/api/endpoint/chat).
#' @param documents Documents to ask about: a result of [ocr()], a URL, a file
#'   from [file_upload()], or a list of them.
#' @param model The model to use. See [models()].
#' @param temperature Higher values make the reply more random. The API
#'   recommends values between 0 and 0.7.
#' @param max_tokens Maximum number of tokens in the reply.
#'
#' @return A `gagnant_chat` object: a list with the fields that the API
#'   returned. Use [chat_text()] and [chat_usage()] to work with it.
#' @export
#' @examplesIf FALSE
#' reply <- chat_complete("What is the capital of France?")
#' reply
#' chat_text(reply)
#'
#' # continue from the reply
#' chat_complete(list(reply, "And of Italy?"))
#'
#' # give instructions
#' chat_complete(list(system = "Answer in one word.", user = "Capital of France?"))
#'
#' # ask about a document
#' doc <- ocr("report.pdf")
#' chat_complete("What are the main findings? Cite the pages.", documents = doc)
chat_complete <- function(messages,
                          ...,
                          documents = NULL,
                          model = "mistral-small-latest",
                          temperature = NULL,
                          max_tokens = NULL) {
  messages <- as_messages(messages)
  messages <- add_documents(messages, documents)
  options <- list(temperature = temperature, max_tokens = max_tokens)
  options <- c(options, chat_options(...))

  req <- req_chat(messages, model = model, options = compact(options))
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

chat_options <- function(..., error_call = caller_env()) {
  options <- list2(...)
  if (!(length(options) == 0 || is_named(options))) {
    cli::cli_abort(
      c(
        "Arguments in {.arg ...} must be named.",
        i = "To send several messages, put them in a list."
      ),
      call = error_call
    )
  }
  if ("stream" %in% names(options)) {
    cli::cli_abort("{.fn chat_complete} does not support streaming yet.", call = error_call)
  }
  options
}

# Messages ---------------------------------------------------------------------

as_messages <- function(x, error_call = caller_env()) {
  if (inherits(x, "gagnant_chat")) {
    return(chat_history(x, error_call = error_call))
  }
  if (is.list(x) && is_string(x[["role"]])) {
    return(list(x))
  }
  if ((!is.list(x) && !is.character(x)) || length(x) == 0) {
    cli::cli_abort(
      "{.arg messages} must be a string or a list of messages, not {.obj_type_friendly {x}}.",
      call = error_call
    )
  }

  out <- Map(as_message, as.list(x), names2(x), MoreArgs = list(error_call = error_call))
  unlist(unname(out), recursive = FALSE)
}

# A list of messages: a previous result stands for several.
as_message <- function(x, role, error_call = caller_env()) {
  if (!is_string(x) || is.na(x)) {
    if (nzchar(role) || is.character(x)) {
      cli::cli_abort("Each message must be a single string.", call = error_call)
    }
    return(as_messages(x, error_call = error_call))
  }
  if (!nzchar(role)) {
    role <- "user"
  }
  check_choice(role, c("system", "user", "assistant"), "role", error_call)
  list(list(role = role, content = x))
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

# Documents --------------------------------------------------------------------

add_documents <- function(messages, documents, error_call = caller_env()) {
  if (is.null(documents)) {
    return(messages)
  }
  if (!is.list(documents) || is.object(documents)) {
    documents <- as.list(if (is.object(documents)) list(documents) else documents)
  }
  chunks <- lapply(documents, document_chunk, error_call = error_call)

  n <- length(messages)
  if (!identical(messages[[n]]$role, "user")) {
    cli::cli_abort(
      "{.arg documents} can only be added when the last message is from the user.",
      call = error_call
    )
  }
  content <- messages[[n]]$content
  if (is.character(content)) {
    content <- list(text_chunk(content))
  }
  messages[[n]]$content <- c(unname(chunks), content)
  messages
}

document_chunk <- function(x, error_call = caller_env()) {
  if (inherits(x, "gagnant_ocr")) {
    source <- gsub("\"", "'", attr(x, "source") %||% "unknown", fixed = TRUE)
    text <- paste0(
      "<document source=\"", source, "\">\n",
      ocr_markdown(x, page_markers = TRUE),
      "\n</document>"
    )
    return(text_chunk(text))
  }
  if (inherits(x, "gagnant_file")) {
    return(ocr_file_chunk(x))
  }
  if (is_string(x) && is_url(x)) {
    return(ocr_url_chunk(x))
  }

  hint <- if (is_string(x)) "To use a local file, read it first: {.code documents = ocr(\"{x}\")}."
  cli::cli_abort(
    c(
      "{.arg documents} must be results of {.fn ocr}, URLs, or files from {.fn file_upload}.",
      i = hint
    ),
    call = error_call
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
