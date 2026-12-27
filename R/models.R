#' List the available models
#'
#' @return A tibble with one row per model. The `model` column holds everything
#'   that the API returned about it, including fields without their own column.
#' @export
#' @examples
#' \dontrun{
#' models()
#' }
models <- function() {
  resp_models(perform(req_models()))
}

req_models <- function(error_call = caller_env()) {
  req_gagnant("v1", "models", error_call = error_call)
}

resp_models <- function(resp) {
  models <- httr2::resp_body_json(resp)$data
  tibble(
    id = field(models, "id"),
    name = field(models, "name"),
    description = field(models, "description"),
    max_context_length = field(models, "max_context_length", integer()),
    created = as_time(field(models, "created", double())),
    model = models
  )
}
