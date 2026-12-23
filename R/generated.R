# What the generated functions use. They are written by data-raw/generator, from the
# API spec: see CONTRIBUTING.md.

call_api <- function(method, path, query = list(), body = NULL, repeatable = TRUE, error_call = caller_env()) {
  req <- inject(req_gagnant(!!!path, repeatable = repeatable, error_call = error_call))
  req <- req_query(req, !!!compact(query))
  if (!is.null(body)) {
    body <- compact(body)
    # without fields, still an object
    req <- httr2::req_body_json(req, if (length(body)) body else set_names(list(), character()))
  }
  perform(httr2::req_method(req, method), error_call = error_call)
}

#' List objects, page after page
#'
#' @param items Where the items are in a response: names, or nothing when the response
#'   is an array.
#' @param pages How to get the next page: a list with its `type`, the parameters `size`
#'   and `at`, and the `first` page or the field `after` that has the next token.
#' @param columns Names and types of the columns, by name of the field.
#' @noRd
list_api <- function(path, query = list(), items, pages = NULL, columns, class, max = Inf, error_call = caller_env()) {
  check_max(max, error_call = error_call)
  size <- min(pages$limit %||% 100, ceiling(max))
  if (!is.null(pages$size)) query[[pages$size]] <- size
  at <- pages$first
  found <- list()

  repeat {
    if (!is.null(at)) query[[pages$at]] <- at
    body <- httr2::resp_body_json(call_api("GET", path, query = query, error_call = error_call))
    new <- if (length(items)) body[[items]] else body
    found <- c(found, new)
    if (is.null(pages) || length(new) == 0 || length(found) >= max) break

    previous <- at
    at <- switch(
      pages$type,
      token = body[[pages$after]],
      page = at + 1,
      offset = at + length(new)
    )
    if (is.null(at) || identical(at, "") || identical(at, previous)) break
  }
  tibble_objects(utils::head(found, max), columns, class)
}

tibble_objects <- function(x, columns, class) {
  out <- lapply(names(columns), function(name) {
    switch(
      columns[[name]],
      time = as_iso_time(field(x, name)),
      field(x, name, vector(columns[[name]]))
    )
  })
  names(out) <- snake_case(names(columns))
  out[[sub("^gagnant_", "", class)]] <- lapply(x, new_object, class = class)
  tibble(!!!out)
}

# `inside`: the field that has the object, when it is not the whole response.
resp_object <- function(resp, class, inside = NULL) {
  body <- httr2::resp_body_json(resp)
  new_object(if (is.null(inside)) body else body[[inside]], class)
}

new_object <- function(x, class) {
  structure(x, class = c(class, "gagnant_object"))
}

snake_case <- function(x) {
  tolower(gsub("[.]", "_", gsub("([a-z0-9])([A-Z])", "\\1_\\2", x)))
}

# An object, or its identifier.
object_id <- function(x, class, field = "id", arg = caller_arg(x), error_call = caller_env()) {
  if (inherits(x, class)) x <- x[[field]]
  if (!is_string(x) || is.na(x) || !nzchar(x)) {
    cli::cli_abort("{.arg {arg}} must be a {.cls {class}} object, or its identifier, not {.obj_type_friendly {x}}.", call = error_call)
  }
  x
}

# A number or a string that is in the path.
path_value <- function(x, arg = caller_arg(x), error_call = caller_env()) {
  if (is_scalar_integerish(x, finite = TRUE)) return(format(x, scientific = FALSE))
  check_string(x, arg = arg, error_call = error_call)
  x
}

# JSON has no vectors of length 1: they would become single values.
as_array <- function(x) {
  if (is.character(x) || is.numeric(x) || is.logical(x)) as.list(x) else x
}

# The input of a workflow: an object, also when it is empty.
as_input <- function(x) {
  if (is.list(x) && length(x) == 0) set_names(list(), character()) else x
}

as_schedule <- function(x, error_call = caller_env()) {
  if (!is_bare_list(x) || !is_named(x)) {
    cli::cli_abort("{.arg definition} must be a named list, not {.obj_type_friendly {x}}.", call = error_call)
  }
  x[["input"]] <- as_input(x[["input"]] %||% list())
  if (!is.null(x[["cron_expressions"]])) x[["cron_expressions"]] <- as_array(x[["cron_expressions"]])
  x
}

# A shortcut for an object with one field that matters.
wrap <- function(x, name) {
  if (is.character(x)) set_names(list(x), name) else x
}

#' @export
print.gagnant_object <- function(x, ...) {
  cat("<", class(x)[[1]], ">\n", sep = "")
  single <- Filter(function(value) is.atomic(value) && length(value) == 1, unclass(x))
  for (name in names(single)) {
    value <- gsub("\\s+", " ", format(single[[name]]))
    cat(name, ": ", if (nchar(value) > 60) paste0(substr(value, 1, 57), "...") else value, "\n", sep = "")
  }
  rest <- setdiff(names(x), names(single))
  if (length(rest)) cat("and: ", paste(rest, collapse = ", "), "\n", sep = "")
  invisible(x)
}
