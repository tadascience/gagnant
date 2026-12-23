#' Let a model ask for R functions to be called
#'
#' @description
#' A model cannot run anything by itself. It can ask for a tool to be called, and
#' use the result that you send back:
#'
#' 1. `tool_function()` describes an R function to the model. Give it in the `tools`
#'    argument of [chat_complete()].
#' 2. `chat_tool_calls()` shows which calls the model asks for in its reply. **None
#'    has run at this point.**
#' 3. `chat_tool_results()` **runs the functions**, and returns their results. Give
#'    them to [chat_complete()], without a prompt, for the model to continue.
#'
#' The model may then ask for more calls: repeat the last step until
#' `chat_tool_calls()` has no rows.
#'
#' @section Safety:
#' The model chooses the arguments, and what it has read can influence it, such as
#' instructions hidden in a document. Look at `chat_tool_calls()` before running
#' anything that writes, sends or deletes. `chat_tool_results()` only runs the tools
#' that you give it, with the arguments that their `parameters` describe. The
#' functions should check the values.
#'
#' The results are sent to Mistral, and so are the messages of errors.
#'
#' @section Answering without running:
#' To refuse a call, or to answer it in another way, give the reply and a message
#' for each call, with the `id` from `chat_tool_calls()`:
#'
#' ```r
#' chat_complete(
#'   reply,
#'   list(role = "tool", tool_call_id = id, content = "Not allowed.")
#' )
#' ```
#'
#' @param fn A function. Its result is sent as it is when it is a string, as text
#'   when it comes from [ocr()], and as JSON otherwise.
#' @param description What the function does, and when to use it. The model
#'   chooses from this.
#' @param parameters The arguments of the function, as a
#'   [JSON schema](https://json-schema.org) of type object: a string of JSON, or
#'   the same as an R list. `NULL` for a function without arguments.
#' @param name The name of the tool for the model. By default, the name of the
#'   function.
#' @param x A result of [chat_complete()], or a conversation from
#'   [conversation_start()].
#' @param tools A tool from `tool_function()`, or a list of them.
#'
#' @return
#' * `tool_function()`: a `gagnant_tool` object, which can still be called like the
#'   function.
#' * `chat_tool_calls()`: a tibble with one row per call, and the columns `id`,
#'   `name` and `arguments`, a list-column. Arguments that are not valid JSON are
#'   left as a string.
#' * `chat_tool_results()`: a `gagnant_tool_results` object, for [chat_complete()]
#'   or [conversation_append()]. Its `results` are a tibble with the columns `id`,
#'   `name`, `content` and `is_error`. When a function fails, there is a warning, and the model receives
#'   the message of the error.
#'
#' @name chat_tools
#' @examplesIf FALSE
#' get_weather <- function(city) paste("Heavy rain in", city)
#'
#' weather <- tool_function(
#'   get_weather,
#'   description = "Current weather in a city",
#'   parameters = r"({
#'     "type": "object",
#'     "properties": {"city": {"type": "string"}},
#'     "required": ["city"]
#'   })"
#' )
#'
#' reply <- chat_complete("Do I need an umbrella in Lyon?", tools = weather)
#' chat_tool_calls(reply)
#'
#' reply |>
#'   chat_tool_results(weather) |>
#'   chat_complete(tools = weather)
NULL

#' @rdname chat_tools
#' @export
tool_function <- function(fn, description, parameters = NULL, name = NULL) {
  if (is.null(name)) {
    name <- substitute(fn)
    if (!is.symbol(name)) {
      cli::cli_abort("{.arg name} is needed when {.arg fn} is not the name of a function.")
    }
    name <- as.character(name)
  }
  if (!is.function(fn)) {
    cli::cli_abort("{.arg fn} must be a function, not {.obj_type_friendly {fn}}.")
  }
  check_string(description)
  check_string(name)
  if (!grepl("^[A-Za-z0-9_-]{1,64}$", name)) {
    cli::cli_abort(
      "{.arg name} can only have letters, digits, {.val _} and {.val -}, and at most 64 of them, not {.val {name}}."
    )
  }

  parameters <- check_schema(parameters %||% list(type = "object", properties = list()), "parameters")
  unknown <- setdiff(names(parameters$properties), names(formals(args(fn))))
  if (length(unknown) && !"..." %in% names(formals(args(fn)))) {
    cli::cli_abort("{.arg parameters} has {.field {unknown}}, which {.fn {name}} does not have as {?an argument/arguments}.")
  }
  structure(
    # built-in functions, such as sum(), cannot have attributes
    as_closure(fn),
    tool = list(name = name, description = description, parameters = parameters),
    class = c("gagnant_tool", "function")
  )
}

tool_info <- function(tool) {
  attr(tool, "tool")
}

#' @rdname chat_tools
#' @export
chat_tool_calls <- function(x) {
  check_chat(x)
  calls <- waiting_calls(x)
  functions <- lapply(calls, `[[`, "function")
  tibble(
    id = field(calls, "id"),
    name = field(functions, "name"),
    arguments = lapply(functions, function(f) parse_arguments(f$arguments))
  )
}

#' @rdname chat_tools
#' @export
chat_tool_results <- function(x, tools) {
  check_chat(x)
  tools <- as_tools(tools)
  calls <- chat_tool_calls(x)
  if (nrow(calls) == 0) {
    cli::cli_abort("The model does not ask for any tool.")
  }

  runnable <- Filter(function(tool) inherits(tool, "gagnant_tool"), tools)
  names(runnable) <- vapply(runnable, function(tool) tool_info(tool)$name, "")
  missing <- setdiff(calls$name, names(runnable))
  if (length(missing)) {
    # before running anything
    cli::cli_abort(c(
      "The model asks for {.val {missing}}, which {?is/are} not in {.arg tools}.",
      i = "See {.help chat_tool_results} to answer without running a tool."
    ))
  }

  results <- Map(function(name, arguments) run_tool(runnable[[name]], arguments), calls$name, calls$arguments)
  results <- tibble(
    id = calls$id,
    name = calls$name,
    content = field(results, "content"),
    is_error = field(results, "is_error", logical())
  )
  messages <- lapply(seq_len(nrow(results)), function(i) {
    list(
      role = "tool", tool_call_id = results$id[[i]],
      name = results$name[[i]], content = results$content[[i]]
    )
  })
  # Mistral already has the history of a conversation
  if (inherits(x, "gagnant_conversation")) {
    out <- list(results = results, messages = messages, conversation = x)
  } else {
    out <- list(results = results, messages = c(chat_history(x), messages))
  }
  structure(out, class = "gagnant_tool_results")
}

run_tool <- function(tool, arguments) {
  problem <- argument_problem(tool, arguments)
  if (!is.null(problem)) {
    return(tool_error(tool, problem))
  }
  tryCatch(
    list(content = tool_content(do.call(unclass(tool), arguments, quote = TRUE)), is_error = FALSE),
    error = function(cnd) tool_error(tool, conditionMessage(cnd))
  )
}

# The model could otherwise reach arguments that were not described to it.
argument_problem <- function(tool, arguments) {
  if (!is.list(arguments)) {
    return("The arguments are not a valid JSON object.")
  }
  unknown <- setdiff(names(arguments), names(tool_info(tool)$parameters$properties))
  if (length(unknown)) {
    return(paste0("Unknown arguments: ", paste(unknown, collapse = ", "), "."))
  }
  missing <- setdiff(unlist(tool_info(tool)$parameters$required), names(arguments))
  if (length(missing)) {
    return(paste0("Missing arguments: ", paste(missing, collapse = ", "), "."))
  }
}

tool_error <- function(tool, message) {
  message <- redact_key(message)
  cli::cli_warn(
    c("The tool {.val {tool_info(tool)$name}} failed. The model will be told why.", x = "{message}"),
    class = "gagnant_warning_tool_failed"
  )
  list(content = paste("Error:", message), is_error = TRUE)
}

tool_content <- function(x) {
  if (inherits(x, "gagnant_ocr")) {
    return(ocr_markdown(x, page_markers = TRUE))
  }
  if (is_string(x) && !is.na(x)) {
    return(as.character(x))
  }
  as.character(jsonlite::toJSON(x, auto_unbox = TRUE, null = "null", na = "null", digits = NA))
}

as_tools <- function(tools, error_call = caller_env()) {
  if (inherits(tools, "gagnant_tool") || (is_bare_list(tools) && is_string(tools[["type"]]))) {
    tools <- list(tools)
  }
  ok <- is_bare_list(tools) && length(tools) > 0 && all(vapply(tools, function(tool) {
    inherits(tool, "gagnant_tool") || (is_bare_list(tool) && is_string(tool[["type"]]))
  }, NA))
  if (!ok) {
    cli::cli_abort("{.arg tools} must be a tool from {.fn tool_function}, or a list of them.", call = error_call)
  }
  names <- unlist(lapply(tools, function(tool) if (inherits(tool, "gagnant_tool")) tool_info(tool)$name))
  if (anyDuplicated(names)) {
    cli::cli_abort("Several tools have the same name: {.val {unique(names[duplicated(names)])}}.", call = error_call)
  }
  unname(tools)
}

# Tools in the format of the API are left as they are, such as those that run at
# Mistral.
tools_field <- function(tools, error_call = caller_env()) {
  if (is.null(tools)) {
    return(NULL)
  }
  lapply(as_tools(tools, error_call = error_call), function(tool) {
    if (!inherits(tool, "gagnant_tool")) {
      return(tool)
    }
    list(type = "function", `function` = tool_info(tool))
  })
}

# The calls of the last message, which are the ones without a result.
pending_calls <- function(messages) {
  last <- if (length(messages)) messages[[length(messages)]]
  if (identical(last$role, "assistant")) last$tool_calls %||% list() else list()
}

waiting_calls <- function(x) {
  if (inherits(x, "gagnant_conversation")) {
    return(pending_calls(reply_messages(x)[[1]]))
  }
  pending_calls(chat_history(x))
}

# The arguments are JSON in a string, or already an object.
parse_arguments <- function(x) {
  if (!is_string(x)) {
    return(x %||% list())
  }
  if (!nzchar(trimws(x))) {
    return(list())
  }
  parsed <- tryCatch(jsonlite::parse_json(x, simplifyVector = TRUE), error = function(cnd) NULL)
  if (is.list(parsed) && !is.data.frame(parsed) && (length(parsed) == 0 || is_named(parsed))) parsed else x
}

#' @export
print.gagnant_tool <- function(x, ...) {
  info <- tool_info(x)
  cat("<gagnant_tool> ", info$name, "(", paste(names(info$parameters$properties), collapse = ", "), ")\n", sep = "")
  cat(info$description, "\n", sep = "")
  invisible(x)
}

#' @export
print.gagnant_tool_results <- function(x, ...) {
  cat("<gagnant_tool_results> ", plural(nrow(x$results), "result"), "\n", sep = "")
  for (i in seq_len(nrow(x$results))) {
    content <- gsub("\\s+", " ", x$results$content[[i]])
    cat(cli::ansi_strtrim(paste0(x$results$name[[i]], ": ", content), cli::console_width()), "\n", sep = "")
  }
  invisible(x)
}
