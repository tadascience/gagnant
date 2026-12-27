#' Complete code
#'
#' `code_complete()` writes the code that comes after `prompt`, or between `prompt`
#' and `suffix`. To ask for code in words, use [chat_complete()].
#'
#' @param prompt The code before the gap, as a string.
#' @param suffix The code after the gap, as a string.
#' @param stop Strings that end the completion, such as `"\n\n"`.
#' @param options Other fields of the request, as a named list.
#' @param ... These dots are for future extensions and must be empty.
#' @inheritParams chat_complete
#'
#' @return A `gagnant_chat` object, as from [chat_complete()]. Get the code with
#'   [chat_text()].
#'
#' @export
#' @examples
#' \dontrun{
#' code <- code_complete(
#'   "celsius <- function(fahrenheit) {\n",
#'   suffix = "\n}\ncelsius(212)",
#'   max_tokens = 50
#' )
#' chat_text(code)
#' }
code_complete <- function(prompt,
                          suffix = NULL,
                          ...,
                          model = "codestral-latest",
                          temperature = NULL,
                          max_tokens = NULL,
                          stop = NULL,
                          stream = FALSE,
                          options = list()) {
  check_dots_empty()
  check_string(prompt)
  if (!is.null(suffix)) check_string(suffix)
  if (!is.null(stop) && (!is.character(stop) || anyNA(stop))) {
    cli::cli_abort("{.arg stop} must be a character vector, not {.obj_type_friendly {stop}}.")
  }
  check_options(options, c("model", "prompt", "suffix", "temperature", "max_tokens", "stop", "stream"))
  streaming <- check_stream(stream)

  fields <- compact(list(
    prompt = prompt, suffix = suffix, temperature = temperature, max_tokens = max_tokens,
    stop = if (length(stop)) as.list(stop), stream = if (streaming) TRUE
  ))
  req <- req_code(model, c(fields, options))
  messages <- list(list(role = "user", content = prompt))
  if (!streaming) {
    return(resp_chat(perform(req), messages = messages))
  }
  call <- current_env()
  with_stream(stream, function(on_text) stream_chat(req, messages, on_text = on_text, error_call = call))
}

req_code <- function(model, fields, error_call = caller_env()) {
  check_string(model, error_call = error_call)
  req <- req_gagnant("v1", "fim", "completions", error_call = error_call)
  httr2::req_body_json(req, c(list(model = model), fields))
}
