# Streaming: perform_stream() is to perform() what a stream of events is to a
# response. It works for every endpoint that streams.

#' Perform a request, and handle its events as they arrive
#'
#' The connection is closed when the function ends, also after an error or an
#' interrupt.
#'
#' @param on_event Function called with the parsed data of each event.
#' @return Did the stream end with `[DONE]`? Not all endpoints send it.
#' @noRd
perform_stream <- function(req, on_event, error_call = caller_env()) {
  resp <- open_stream(req, error_call = error_call)
  on.exit(close(resp), add = TRUE)

  repeat {
    event <- next_event(resp, error_call = error_call)
    if (is.null(event)) {
      return(FALSE)
    }
    if (identical(trimws(event$data), "[DONE]")) {
      return(TRUE)
    }
    data <- jsonlite::parse_json(event$data)
    abort_event(data, error_call = error_call)
    on_event(data)
  }
}

open_stream <- function(req, error_call = caller_env()) {
  # httr2 reads the body of what it considers an error, which is needed for its
  # message. Otherwise it stays in the connection.
  req <- httr2::req_error(req, is_error = function(resp) httr2::resp_status(resp) >= 400)
  tryCatch(
    httr2::req_perform_connection(req, blocking = FALSE),
    httr2_http = function(cnd) abort_api(cnd$resp, error_call = error_call),
    httr2_failure = function(cnd) abort_connection(cnd, error_call = error_call)
  )
}

# Waits for the next event, or returns NULL at the end. The connection does not
# block, because httr2 would then hold back the events until its buffer is full.
next_event <- function(resp, error_call = caller_env()) {
  repeat {
    event <- tryCatch(
      httr2::resp_stream_sse(resp),
      error = function(cnd) abort_connection(cnd, error_call = error_call)
    )
    if (!is.null(event) || httr2::resp_stream_is_complete(resp)) {
      return(event)
    }
    Sys.sleep(0.02)
  }
}

# An error can happen after the stream has started, with a status of 200.
abort_event <- function(data, error_call = caller_env()) {
  is_error <- identical(data[["object"]], "error") || !is.null(data[["error"]]) ||
    identical(data[["type"]], "conversation.response.error")
  if (!is_error) {
    return(invisible())
  }
  api_message <- redact_key(
    format_error_message(data[["message"]] %||% data[["detail"]] %||% data[["error"]])
  )
  cli::cli_abort(
    c(
      "The Mistral API returned an error during the reply.",
      x = if (!is.null(api_message)) "{api_message}"
    ),
    class = c("gagnant_error_stream", "gagnant_error"),
    api_message = api_message,
    call = error_call
  )
}

# The `stream` argument is TRUE, FALSE, or a function called with the text.
check_stream <- function(stream, error_call = caller_env()) {
  if (is.function(stream)) {
    return(TRUE)
  }
  check_bool(stream, error_call = error_call)
  stream
}

with_stream <- function(stream, run) {
  if (is.function(stream)) {
    return(run(stream))
  }
  # end the line, also after an error or an interrupt
  on.exit(cat("\n"), add = TRUE)
  invisible(run(print_text))
}

print_text <- function(text) {
  cat(text)
  utils::flush.console()
}

warn_incomplete <- function() {
  cli::cli_warn(
    "The connection ended before the reply was complete.",
    class = "gagnant_warning_incomplete"
  )
}

# Chat -------------------------------------------------------------------------

# Streams a reply, calling `on_text` with each new piece of text, and returns
# the same object as without streaming.
stream_chat <- function(req, messages, on_text, schema = NULL, error_call = caller_env()) {
  reply <- list()
  done <- perform_stream(req, error_call = error_call, function(chunk) {
    reply <<- add_chunk(reply, chunk)
    for (choice in chunk$choices) {
      text <- content_text(choice$delta$content)
      if (nzchar(text) && !identical(choice$delta$role, "tool")) on_text(text)
    }
  })
  reply <- finish_chunks(reply)

  complete <- length(reply$choices) > 0 && !is.null(reply$choices[[1]]$finish_reason)
  if (!done && !complete) {
    warn_incomplete()
  }
  new_chat(reply, messages, schema = schema)
}

add_chunk <- function(reply, chunk) {
  choices <- reply$choices %||% list()
  for (new in chunk$choices) {
    key <- as.character(new$index %||% 0)
    choice <- choices[[key]] %||% list(index = new$index %||% 0L, messages = list())

    message_key <- as.character(new$delta$index %||% 0)
    choice$messages[[message_key]] <- add_delta(choice$messages[[message_key]], new$delta)

    rest <- compact(new[setdiff(names(new), c("index", "delta"))])
    if (identical(rest$finish_reason, "")) rest$finish_reason <- NULL
    choice[names(rest)] <- rest
    choices[[key]] <- choice
  }

  fields <- compact(chunk[setdiff(names(chunk), "choices")])
  reply[names(fields)] <- fields
  reply$choices <- choices
  reply
}

add_delta <- function(message, delta) {
  message <- message %||% list(role = "assistant", content = list())
  content <- delta$content
  if (!is.null(content)) {
    message$content <- c(message$content, if (is.list(content)) content else list(content))
  }
  for (call in delta$tool_calls) {
    message$tool_calls <- add_tool_call(message$tool_calls %||% list(), call)
  }
  rest <- compact(delta[setdiff(names(delta), c("content", "tool_calls", "index"))])
  message[names(rest)] <- rest
  message
}

# A call can arrive in several pieces, which have the same index. The arguments
# are then to be put together. An identifier of "null" stands for no identifier.
add_tool_call <- function(calls, new) {
  if (identical(new$id, "null")) new$id <- NULL
  same <- vapply(calls, function(call) {
    identical(call$index %||% 0L, new$index %||% 0L) &&
      (is.null(new$id) || identical(call$id, new$id))
  }, NA)
  if (!any(same)) {
    return(c(calls, list(new)))
  }

  i <- max(which(same))
  arguments <- new[["function"]]$arguments
  if (is_string(arguments)) {
    calls[[i]][["function"]]$arguments <- paste0(calls[[i]][["function"]]$arguments, arguments)
  }
  calls
}

finish_chunks <- function(reply) {
  if (!is.null(reply$object)) reply$object <- "chat.completion"
  reply$choices <- lapply(unname(reply$choices), function(choice) {
    messages <- lapply(unname(choice$messages), function(message) {
      message$content <- join_content(message$content)
      message
    })
    choice$messages <- NULL
    if (length(messages) == 1) {
      c(choice, list(message = messages[[1]]))
    } else {
      c(choice, list(messages = messages))
    }
  })
  reply
}

# Puts pieces of text back together: in a string if there is nothing else, and
# otherwise in chunks.
join_content <- function(pieces) {
  if (length(pieces) == 0) {
    return("")
  }
  if (all(vapply(pieces, is_string, NA))) {
    return(paste(unlist(pieces), collapse = ""))
  }

  out <- list()
  for (piece in pieces) {
    if (is_string(piece)) piece <- text_chunk(piece)
    last <- if (length(out)) out[[length(out)]]
    if (is.null(last) || !identical(last$type, piece$type) || !piece$type %in% c("text", "thinking")) {
      out <- c(out, list(piece))
      next
    }
    if (identical(piece$type, "text")) {
      last$text <- paste0(last$text, piece$text)
    } else {
      thinking <- join_content(c(last$thinking, piece$thinking))
      last[names(piece)] <- piece
      last$thinking <- if (is.list(thinking)) thinking else list()
    }
    out[[length(out)]] <- last
  }
  out
}
