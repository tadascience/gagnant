#' Find harmful or personal content
#'
#' `moderate()` scores texts for categories such as violence, health advice, or
#' personal information (`"pii"`).
#'
#' The scores come from a model, which can be wrong. `flagged` is the decision of
#' Mistral: for a stricter or a looser one, compare `score` to your own threshold.
#'
#' @param x A character vector, or a reply from [chat_complete()]. For a reply, its
#'   last message is scored, given the rest of the chat.
#' @param ... These dots are for future extensions and must be empty.
#' @param model The model.
#'
#' @return A tibble with one row per text and category, and the columns `id`,
#'   `category`, `flagged` and `score`, from 0 to 1. `id` is the name of the text, or
#'   its position.
#'
#' @export
#' @examples
#' \dontrun{
#' scores <- moderate(c(
#'   weather = "Such a lovely day today.",
#'   contact = "Call Ada Lovelace on 555 0199."
#' ))
#' scores[scores$flagged, ]
#'
#' moderate(chat_complete("How do I treat a cold?"))
#' }
moderate <- function(x, ..., model = "mistral-moderation-2603") {
  check_dots_empty()
  check_string(model)
  if (inherits(x, "gagnant_chat")) {
    input <- chat_history(x)
    ids <- "1"
    req <- req_moderate("v1", "chat", "moderations", model = model, input = input)
  } else if (is.character(x) && length(x) > 0 && !anyNA(x)) {
    ids <- names(x) %||% as.character(seq_along(x))
    req <- req_moderate("v1", "moderations", model = model, input = as.list(unname(x)))
  } else {
    cli::cli_abort("{.arg x} must be a character vector without missing values, or a reply from {.fn chat_complete}, not {.obj_type_friendly {x}}.")
  }
  resp_moderate(perform(req), ids)
}

req_moderate <- function(..., model, input, error_call = caller_env()) {
  req <- req_gagnant(..., error_call = error_call)
  httr2::req_body_json(req, list(model = model, input = input))
}

resp_moderate <- function(resp, ids) {
  results <- httr2::resp_body_json(resp)$results
  if (length(results) != length(ids)) {
    cli::cli_abort("The API returned {length(results)} result{?s} for {length(ids)} text{?s}.", class = "gagnant_error", call = NULL)
  }
  categories <- lapply(results, function(result) names(result$category_scores))
  tibble(
    id = rep(ids, lengths(categories)),
    category = as.character(unlist(categories)),
    flagged = as.logical(unlist(Map(function(result, name) result$categories[name], results, categories), use.names = FALSE)),
    score = as.double(unlist(lapply(results, `[[`, "category_scores"), use.names = FALSE))
  )
}
