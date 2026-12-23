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
#' @section Arguments of a tool:
#' `tool_function()` finds the type of each argument in its default value, without
#' running any code. An argument without a default is required.
#'
#' | In the function | For the model |
#' |---|---|
#' | `x` | text, required |
#' | `x = "a"`, `x = NULL` | text |
#' | `x = 1L` | whole number |
#' | `x = 0.5` | number |
#' | `x = TRUE` | true or false |
#' | `x = c("a", "b")` | one of these, as with [match.arg()] |
#'
#' When this is not right, give a list with the type instead of the description:
#' `list(type = "dbl", description = "Price in euros")`. This is needed for a number
#' without a default, and for other defaults, such as `Sys.Date()` or `c(1, 2)`. The
#' list can have other fields of a JSON schema, such as `enum` or `minimum`. The types
#' are:
#'
#' * `"character"`, `"string"`, `"str"` or `"chr"`
#' * `"integer"` or `"int"`
#' * `"numeric"`, `"number"`, `"double"` or `"dbl"`
#' * `"logical"`, `"boolean"`, `"bool"` or `"lgl"`
#'
#' An argument is **a single value, unless its type ends with `[]`**: with `"int[]"`,
#' the function receives a vector of whole numbers. `enum` then has the possible
#' elements. Print the tool to see the result.
#'
#' `"object"` is for a named list, and `"object[]"` for a tibble, with the elements
#' or the columns in `properties`:
#'
#' ```r
#' list(type = "object[]", properties = list(
#'   name = list(type = "chr"),
#'   age = list(type = "int")
#' ))
#' ```
#'
#' There are no dates in JSON: describe a text, such as "A date, as 2026-12-23", and
#' convert it in the function.
#'
#' The model cannot use the arguments that a list of descriptions leaves out.
#'
#' @section Safety:
#' The model chooses the arguments, and what it has read can influence it, such as
#' instructions hidden in a document. Look at `chat_tool_calls()` before running
#' anything that writes, sends or deletes. `chat_tool_results()` only runs the tools
#' that you give it, with the arguments that their `parameters` describe, and when
#' their types are right. Otherwise the function does not run, and the model is told
#' why. The functions should check the rest, such as paths or limits.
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
#' @param parameters What the arguments are, for the model. One of:
#'   * a named list with a description for each argument that the model can use. The
#'     rest comes from the function: see below.
#'   * `NULL`, for all the arguments of the function, without descriptions.
#'   * a [JSON schema](https://json-schema.org) of type object: a string of JSON, or
#'     the same as an R list. It is sent as it is.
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
#' get_weather <- function(city, unit = c("celsius", "fahrenheit")) {
#'   unit <- match.arg(unit)
#'   paste("Heavy rain in", city, "and 12 degrees", unit)
#' }
#'
#' weather <- tool_function(
#'   get_weather,
#'   description = "Current weather in a city",
#'   parameters = list(city = "Name of the city", unit = "Unit of the temperature")
#' )
#' weather
#'
#' # the same, with a JSON schema
#' weather <- tool_function(
#'   get_weather,
#'   description = "Current weather in a city",
#'   parameters = r"({
#'     "type": "object",
#'     "properties": {
#'       "city": {"type": "string", "description": "Name of the city"},
#'       "unit": {"type": "string", "enum": ["celsius", "fahrenheit"]}
#'     },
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

  if (!is_schema(parameters)) {
    parameters <- signature_schema(fn, parameters, name)
  }
  parameters <- check_schema(parameters, "parameters")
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

# A string is JSON. A list is a schema when its type is "object": otherwise its names
# are arguments.
is_schema <- function(x) {
  (is_string(x) && is.null(names(x))) || (is.list(x) && identical(x[["type"]], "object"))
}

# The schema of the arguments of a function, from their default values.
signature_schema <- function(fn, described = NULL, name, error_call = caller_env()) {
  arguments <- as.list(formals(args(fn)))
  dots <- "..." %in% names(arguments)
  arguments <- arguments[names(arguments) != "..."]
  required <- names(arguments)[vapply(arguments, is_missing, NA)]

  if (is.null(described)) {
    described <- set_names(vector("list", length(arguments)), names(arguments))
  }
  if (is.character(described)) {
    described <- as.list(described)
  }
  if (!is_bare_list(described) || (length(described) && !is_named(described)) || anyDuplicated(names(described))) {
    cli::cli_abort(
      "{.arg parameters} must be a named list with a description for each argument, or a JSON schema.",
      call = error_call
    )
  }
  unknown <- setdiff(names(described), names(arguments))
  if (length(unknown) && !dots) {
    cli::cli_abort(
      "{.arg parameters} has {.field {unknown}}, which {.fn {name}} does not have as {?an argument/arguments}.",
      call = error_call
    )
  }
  hidden <- setdiff(required, names(described))
  if (length(hidden)) {
    cli::cli_abort(
      "{.arg parameters} must have {.field {hidden}}: {.fn {name}} needs {?it/them}.",
      call = error_call
    )
  }

  properties <- lapply(set_names(names(described) %||% character()), function(argument) {
    given <- described[[argument]]
    if (is_string(given)) given <- list(description = as.character(given))
    if (!is.null(given) && !(is_bare_list(given) && is_named(given))) {
      cli::cli_abort(
        "{.field {argument}} in {.arg parameters} must be a description, or a named list.",
        call = error_call
      )
    }
    given <- expand_type(given, argument, error_call = error_call)
    if (any(c("type", "enum", "const", "anyOf", "oneOf", "allOf", "$ref") %in% names(given))) {
      return(given)
    }
    type <- if (argument %in% c(required, unknown)) list(type = "string") else default_type(arguments[[argument]])
    if (is.null(type)) {
      cli::cli_abort(
        c(
          "The default value of {.field {argument}} does not tell its type.",
          i = "Give it in {.arg parameters}, such as {.code {argument} = list(type = \"string\")}, or {.code \"string[]\"} for several values."
        ),
        call = error_call
      )
    }
    c(type, given)
  })
  schema <- list(type = "object", properties = properties, additionalProperties = FALSE)
  if (length(required)) schema$required <- as.list(required)
  schema
}

# The type that a default value shows, or NULL. Only constants are looked at, alone or
# in c(): describing a function must not run code.
default_type <- function(x) {
  if (is.null(x)) {
    return(list(type = "string"))
  }
  if (is_call(x, "c") && length(x) > 1) {
    values <- lapply(as.list(x)[-1], default_constant)
    if (any(vapply(values, is.null, NA))) {
      return(NULL)
    }
    x <- unlist(values, use.names = FALSE)
  } else {
    x <- default_constant(x)
  }
  if (is.null(x) || identical(x, NA)) {
    return(NULL)
  }
  type <- switch(typeof(x), character = "string", integer = "integer", double = "number", logical = "boolean")
  if (is.null(type)) {
    return(NULL)
  }
  if (length(x) == 1) {
    list(type = type)
  } else if (type == "string") {
    list(type = type, enum = as.list(x))
  }
}

# The types of JSON schemas, and the names that R users give them.
schema_types <- c(
  string = "string", str = "string", chr = "string", character = "string",
  integer = "integer", int = "integer",
  number = "number", numeric = "number", double = "number", dbl = "number",
  boolean = "boolean", bool = "boolean", logical = "boolean", lgl = "boolean",
  array = "array", object = "object", null = "null"
)

# "int[]" is an array of integers. The fields that are not about the array, such as
# `enum`, are about its elements.
expand_type <- function(x, argument, error_call = caller_env()) {
  if (is_bare_list(x[["properties"]]) && is_named(x[["properties"]])) {
    x$properties <- lapply(set_names(names(x$properties)), function(name) {
      property <- x$properties[[name]]
      # a description, as for an argument
      if (is_string(property)) property <- list(type = "string", description = as.character(property))
      expand_type(property, paste0(argument, "$", name), error_call = error_call)
    })
  }
  if (is_bare_list(x[["items"]])) {
    x$items <- expand_type(x$items, paste0(argument, "$items"), error_call = error_call)
  }
  if (is.null(x[["type"]])) {
    return(x)
  }
  given <- unlist(x[["type"]])
  several <- is_string(given) && endsWith(given, "[]")
  type <- if (several) sub("[]", "", given, fixed = TRUE) else given
  if (!is.character(type) || !all(type %in% names(schema_types))) {
    cli::cli_abort(
      c(
        "{.field {argument}} in {.arg parameters} has an unknown type: {.val {given}}.",
        i = "See {.help gagnant::tool_function} for the types."
      ),
      call = error_call
    )
  }
  x$type <- unname(schema_types[type])
  if (!several) {
    return(x)
  }
  if ("items" %in% names(x)) {
    cli::cli_abort("{.field {argument}} in {.arg parameters} has both {.val {given}} and {.field items}.", call = error_call)
  }
  about_array <- names(x) %in% c("description", "title", "default", "examples", "minItems", "maxItems", "uniqueItems")
  c(list(type = "array", items = x[!about_array]), x[about_array])
}

# A constant, which can be a negative number.
default_constant <- function(x) {
  if (is_call(x, "-", n = 1) && is.numeric(x[[2]])) {
    return(-x[[2]])
  }
  if (is.atomic(x) && length(x) == 1) x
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

  sent <- lapply(waiting_calls(x), function(call) call[["function"]][["arguments"]])
  results <- Map(function(name, json) run_tool(runnable[[name]], json), calls$name, sent)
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

# `json` is what the model sent. It is checked before R simplifies it, which hides
# mistakes: [1, "a"] would be two strings.
run_tool <- function(tool, json) {
  raw <- parse_arguments(json, simplify = FALSE)
  schema <- tool_info(tool)$parameters
  raw <- drop_nulls(raw, schema)
  problem <- argument_problem(raw, schema)
  if (!is.null(problem)) {
    return(tool_error(tool, problem))
  }
  arguments <- parse_arguments(json)[names(raw)]
  tryCatch(
    {
      arguments <- convert_numbers(as_tibbles(arguments, schema), schema)
      list(content = tool_content(do.call(unclass(tool), arguments, quote = TRUE)), is_error = FALSE)
    },
    error = function(cnd) tool_error(tool, conditionMessage(cnd))
  )
}

# Models send null for an optional argument that they do not use: the function has
# its default value.
drop_nulls <- function(raw, schema) {
  if (!is.list(raw)) {
    return(raw)
  }
  unused <- vapply(names(raw), function(name) {
    property <- schema$properties[[name]]
    is.null(raw[[name]]) && !is.null(property[["type"]]) && !name %in% unlist(schema$required) &&
      length(value_problems(NULL, property, name)) > 0
  }, NA)
  if (length(unused)) raw[!unused] else raw
}

# The model could otherwise reach arguments that were not described to it.
argument_problem <- function(raw, schema) {
  if (!is.list(raw)) {
    return("The arguments are not a valid JSON object.")
  }
  unknown <- setdiff(names(raw), names(schema$properties))
  if (length(unknown)) {
    return(paste0("Unknown arguments: ", paste(unknown, collapse = ", "), "."))
  }
  missing <- setdiff(unlist(schema$required), names(raw))
  if (length(missing)) {
    return(paste0("Missing arguments: ", paste(missing, collapse = ", "), "."))
  }
  problems <- unlist(lapply(names(raw), function(name) value_problems(raw[[name]], schema$properties[[name]], name)))
  if (length(problems)) paste(utils::head(problems, 5), collapse = " ")
}

# What is wrong in a value, for the model to correct it. This looks at the types, the
# possible values, and what is inside arrays and objects, not at the rest of a schema.
value_problems <- function(x, schema, where) {
  if (!is.list(schema)) {
    return(NULL)
  }
  types <- unlist(schema[["type"]])
  # one value is a vector in R
  if (identical(types, "array") && !is.list(x) && !is.null(x)) {
    x <- list(x)
  }
  ok <- is.null(types) || any(vapply(types, function(type) has_type(x, type), NA))
  if (ok && length(schema[["enum"]])) {
    ok <- as_json(x) %in% vapply(schema[["enum"]], as_json, "")
  }
  if (!ok) {
    value <- cli::ansi_strtrim(as_json(x), 100)
    return(paste0("`", where, "` must be ", property_type(schema), ", not ", value, "."))
  }

  if (has_type(x, "array") && is.list(schema[["items"]])) {
    return(unlist(lapply(seq_along(x), function(i) value_problems(x[[i]], schema[["items"]], paste0(where, "[", i, "]")))))
  }
  if (has_type(x, "object")) {
    missing <- setdiff(unlist(schema[["required"]]), names(x))
    return(c(
      if (length(missing)) paste0("`", where, "` must have ", paste(missing, collapse = ", "), "."),
      unlist(lapply(intersect(names(x), names(schema[["properties"]])), function(name) {
        value_problems(x[[name]], schema[["properties"]][[name]], paste0(where, ".", name))
      }))
    ))
  }
  NULL
}

has_type <- function(x, type) {
  switch(
    type,
    string = is.character(x),
    integer = is.numeric(x) && x == trunc(x),
    number = is.numeric(x),
    boolean = is.logical(x),
    null = is.null(x),
    array = is.list(x) && is.null(names(x)),
    object = is.list(x) && !is.null(names(x)),
    # not a type that is known here
    TRUE
  )
}

as_json <- function(x) {
  as.character(jsonlite::toJSON(x, auto_unbox = TRUE, null = "null", digits = NA))
}

# JSON has one kind of number: 3 can be for a double, and 3.0 for an integer.
convert_numbers <- function(x, schema) {
  schema <- main_schema(schema)
  type <- schema$type
  if (is.null(x) || is.null(type)) {
    return(x)
  }
  if (is.numeric(x)) {
    # one value, or a vector or matrix for an array
    while (identical(type, "array")) {
      schema <- main_schema(schema$items)
      type <- schema$type
    }
    if (identical(type, "number")) {
      storage.mode(x) <- "double"
    } else if (identical(type, "integer") && all(abs(x) <= .Machine$integer.max, na.rm = TRUE)) {
      storage.mode(x) <- "integer"
    }
    return(x)
  }
  if (is.data.frame(x)) {
    if (type == "array") schema <- main_schema(schema$items)
    x[] <- lapply(set_names(names(x)), function(name) {
      property <- schema$properties[[name]]
      # a list has one value per row
      if (is_bare_list(x[[name]])) lapply(x[[name]], convert_numbers, property) else convert_numbers(x[[name]], property)
    })
  } else if (is.list(x)) {
    x[] <- lapply(seq_along(x), function(i) {
      convert_numbers(x[[i]], if (is.null(names(x))) schema$items else schema$properties[[names(x)[[i]]]])
    })
  }
  x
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
parse_arguments <- function(x, simplify = TRUE) {
  if (is.null(x)) {
    return(list())
  }
  if (!is_string(x)) {
    x <- as_json(x)
  }
  if (!nzchar(trimws(x))) {
    return(list())
  }
  parsed <- tryCatch(jsonlite::parse_json(x, simplifyVector = simplify), error = function(cnd) NULL)
  if (is.list(parsed) && !is.data.frame(parsed) && (length(parsed) == 0 || is_named(parsed))) parsed else x
}

property_type <- function(x, one = "one of") {
  if (identical(x[["type"]], "array") && is.list(x[["items"]])) {
    if (length(x[["items"]][["enum"]])) {
      return(property_type(x[["items"]], "several of"))
    }
    return(paste0(property_type(x[["items"]]), "[]"))
  }
  if (length(x[["enum"]])) {
    return(paste(one, paste(vapply(x[["enum"]], as_json, ""), collapse = ", ")))
  }
  type <- paste(unlist(x[["type"]]), collapse = " or ")
  if (nzchar(type)) type else "any"
}

#' @export
print.gagnant_tool <- function(x, ...) {
  info <- tool_info(x)
  cat("<gagnant_tool> ", info$name, "(", paste(names(info$parameters$properties), collapse = ", "), ")\n", sep = "")
  cat(info$description, "\n", sep = "")
  properties <- info$parameters$properties
  for (name in names(properties)) {
    required <- if (name %in% unlist(info$parameters$required)) ", required"
    description <- properties[[name]][["description"]]
    cat("* ", name, ": ", property_type(properties[[name]]), required, if (is_string(description)) paste0(". ", description), "\n", sep = "")
  }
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
