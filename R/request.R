# The request layer: every endpoint builds its request with req_gagnant() and
# performs it with perform(). See CONTRIBUTING.md.

# The global address, or the one of the region that the user has chosen.
base_url <- function(error_call = caller_env()) {
  region <- api_region(error_call = error_call)
  if (is.null(region)) "https://api.mistral.ai" else paste0("https://api.", region, ".mistral.ai")
}

# A mistake must not send the data elsewhere: it is an error.
api_region <- function(error_call = caller_env()) {
  region <- Sys.getenv("MISTRAL_REGION")
  if (!nzchar(region)) {
    return(NULL)
  }
  if (!region %in% c("eu", "us")) {
    cli::cli_abort(
      "The {.envvar MISTRAL_REGION} environment variable must be {.val eu} or {.val us}, not {.val {region}}.",
      class = "gagnant_error", call = error_call
    )
  }
  region
}

#' Start a request to the Mistral API
#'
#' @param ... Segments of the path, after the host. Each one is escaped, so an
#'   identifier cannot change the endpoint.
#' @param repeatable Can the request be sent again when the server may already
#'   have processed it? `FALSE` for the requests that create something.
#' @noRd
req_gagnant <- function(..., repeatable = TRUE, error_call = caller_env()) {
  path <- vapply(list2(...), utils::URLencode, "", reserved = TRUE)
  if (any(path %in% c(".", ".."))) {
    # they have a meaning in a path, and cannot be escaped
    cli::cli_abort("{.val {path[path %in% c('.', '..')]}} is not an identifier.", call = error_call)
  }

  req <- httr2::request(base_url(error_call = error_call))
  req <- httr2::req_url_path_append(req, path)
  req <- httr2::req_auth_bearer_token(req, api_key(error_call = error_call))
  req <- httr2::req_user_agent(req, user_agent())
  req <- httr2::req_retry(
    req,
    max_tries = 3,
    retry_on_failure = repeatable,
    is_transient = function(resp) is_transient(resp, repeatable)
  )
  # perform() turns error responses into conditions
  httr2::req_error(req, is_error = function(resp) FALSE)
}

#' Add a query to a request
#'
#' httr2 parses the URL again when it adds a query, and may lose the escaping of the
#' path: the query is made apart, and the path is left alone. To use once per request.
#' @noRd
req_query <- function(req, ..., .multi = "explode") {
  query <- httr2::req_url_query(httr2::request(base_url()), ..., .multi = .multi)
  httr2::req_url(req, paste0(req$url, sub("^[^?]*", "", query$url)))
}

api_key <- function(error_call = caller_env()) {
  key <- Sys.getenv("MISTRAL_API_KEY")
  if (identical(key, "")) {
    cli::cli_abort(
      c(
        "The {.envvar MISTRAL_API_KEY} environment variable must be set.",
        i = "Create a key at {.url https://console.mistral.ai/api-keys/}.",
        i = "Set it with {.run usethis::edit_r_environ()}, then restart R."
      ),
      class = c("gagnant_error_no_key", "gagnant_error"),
      call = error_call
    )
  }
  key
}

user_agent <- function() {
  paste0(
    "gagnant/", utils::packageVersion("gagnant"),
    " (https://github.com/tadascience/gagnant)"
  )
}

# A rate limited request was refused, so it is always safe to send again. After
# a server error, the request may have been processed.
is_transient <- function(resp, repeatable) {
  status <- httr2::resp_status(resp)
  status == 429 || (repeatable && status %in% c(500, 502, 503, 504))
}

perform <- function(req, error_call = caller_env()) {
  resp <- tryCatch(
    httr2::req_perform(req),
    httr2_failure = function(cnd) abort_connection(cnd, error_call = error_call)
  )

  if (httr2::resp_status(resp) >= 400) {
    abort_api(resp, error_call = error_call)
  }
  resp
}

abort_connection <- function(cnd, error_call = caller_env()) {
  reason <- conditionMessage(cnd$parent %||% cnd)
  cli::cli_abort(
    c("Could not reach the Mistral API, or lost the connection.", x = "{reason}"),
    class = c("gagnant_error_connection", "gagnant_error"),
    call = error_call
  )
}

abort_api <- function(resp, error_call = caller_env()) {
  status <- httr2::resp_status(resp)
  api_message <- redact_key(resp_error_message(resp))
  region <- api_region(error_call = error_call)
  # the reply of a regional address that does not have this part of the API
  elsewhere <- !is.null(region) && status == 404 && grepl("no Route matched", api_message %||% "", fixed = TRUE)
  no_model <- !is.null(region) && grepl("Invalid model", api_message %||% "", fixed = TRUE)
  if (elsewhere) api_message <- paste0("This is not available at api.", region, ".mistral.ai.")

  # The condition does not hold the request, whose headers have the key.
  cli::cli_abort(
    c(
      "The Mistral API returned an error: HTTP {status} {httr2::resp_status_desc(resp)}.",
      x = if (!is.null(api_message)) "{api_message}",
      i = if (status == 401) "Is the key in {.envvar MISTRAL_API_KEY} valid?",
      i = if (elsewhere) "It was not sent to another address. See {.topic gagnant::regions}.",
      i = if (no_model) "{.fn models} lists the ones of {.val {region}}: see {.topic gagnant::regions}."
    ),
    class = c(
      if (elsewhere) "gagnant_error_region",
      paste0("gagnant_error_http_", status),
      "gagnant_error_http",
      "gagnant_error"
    ),
    status = status,
    api_message = api_message,
    call = error_call
  )
}

# Errors come in several shapes: a `message` or a `detail`, either of which can
# be a string or a list of validation errors.
resp_error_message <- function(resp) {
  if (!httr2::resp_has_body(resp)) {
    return(NULL)
  }
  body <- tryCatch(
    httr2::resp_body_json(resp, check_type = FALSE),
    error = function(cnd) NULL
  )
  if (!is.list(body)) {
    return(NULL)
  }
  format_error_message(body[["message"]] %||% body[["detail"]] %||% body[["error"]])
}

format_error_message <- function(x) {
  if (is_string(x)) {
    return(x)
  }
  if (!is.list(x) || length(x) == 0) {
    return(NULL)
  }
  if (!is.null(names(x))) {
    return(format_error_message(x[["message"]] %||% x[["detail"]]))
  }

  messages <- lapply(x, function(error) {
    if (!is.list(error) || !is_string(error[["msg"]])) {
      return(NULL)
    }
    where <- paste(unlist(error[["loc"]]), collapse = ".")
    if (nzchar(where)) paste0(where, ": ", error[["msg"]]) else error[["msg"]]
  })
  messages <- unlist(messages)
  if (length(messages)) paste(messages, collapse = "; ")
}

redact_key <- function(x) {
  key <- Sys.getenv("MISTRAL_API_KEY")
  if (is.null(x) || !nzchar(key)) {
    return(x)
  }
  gsub(key, "<REDACTED>", x, fixed = TRUE)
}
