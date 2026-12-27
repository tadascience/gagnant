#' Turn text into numbers that capture its meaning
#'
#' An embedding is a vector of numbers. Texts with a similar meaning have similar
#' vectors, even without any word in common. This is useful to search by meaning,
#' to find groups of texts, or as the input of a model.
#'
#' Long inputs are split into several requests, sent one after the other. If one of
#' them fails, there is no result. A single text that is too long for the model is
#' an error of the API: split it first, for example by page with [ocr_pages()].
#'
#' @param text A character vector, without missing values or empty strings.
#' @param model The model to use: `"mistral-embed"`, or `"codestral-embed"` for
#'   code. Only compare embeddings that come from the same model.
#' @param dimension Number of values for each text, for the models that let you
#'   choose, such as `"codestral-embed"`. By default, Mistral decides.
#' @param options A named list with other fields of the request.
#'
#' @return A numeric matrix with one row per text, in the same order. The names
#'   of `text` are the names of the rows.
#' @export
#' @examples
#' \dontrun{
#' # the pages that are closest to a question
#' pages <- ocr_pages(ocr("report.pdf"))
#' x <- embeddings(pages$markdown)
#' question <- embeddings("How did the number of employees change?")
#'
#' cosine <- function(x, y) {
#'   tcrossprod(x, y) / tcrossprod(sqrt(rowSums(x^2)), sqrt(rowSums(y^2)))
#' }
#' pages$page[order(cosine(x, question), decreasing = TRUE)]
#' }
embeddings <- function(text, model = "mistral-embed", dimension = NULL, options = list()) {
  check_texts(text)
  check_string(model)
  if (!is.null(dimension) && !(is_scalar_integerish(dimension, finite = TRUE) && dimension >= 1)) {
    cli::cli_abort("{.arg dimension} must be a whole number, at least 1.")
  }
  check_options(options, own = c("model", "input", "output_dimension", "encoding_format"))

  rows <- lapply(split_texts(text), function(input) {
    resp_embeddings(perform(req_embeddings(input, model, dimension, options)), n = length(input))
  })
  out <- do.call(rbind, rows)
  rownames(out) <- names(text)
  out
}

req_embeddings <- function(input, model, dimension = NULL, options = list(), error_call = caller_env()) {
  body <- compact(list(model = model, input = as.list(unname(input)), output_dimension = dimension))
  httr2::req_body_json(req_gagnant("v1", "embeddings", error_call = error_call), c(body, options))
}

resp_embeddings <- function(resp, n, error_call = caller_env()) {
  data <- httr2::resp_body_json(resp)$data
  if (length(data) != n) {
    cli::cli_abort("The API returned {length(data)} embedding{?s} for {n} text{?s}.", call = error_call)
  }
  embedding_matrix(data)
}

embedding_matrix <- function(data) {
  data <- data[order(field(data, "index", integer()))]
  do.call(rbind, lapply(data, function(x) as.double(unlist(x$embedding))))
}

# A request has a limit of 16384 tokens, which cannot be counted here. English has
# about 4 bytes per token, and other text rarely less than 2.5.
split_texts <- function(text, max_texts = 128, max_bytes = 40000) {
  bytes <- nchar(text, type = "bytes")
  group <- integer(length(text))
  current <- 1L
  size <- 0
  n <- 0
  for (i in seq_along(text)) {
    if (n > 0 && (n == max_texts || size + bytes[[i]] > max_bytes)) {
      current <- current + 1L
      size <- 0
      n <- 0
    }
    group[[i]] <- current
    size <- size + bytes[[i]]
    n <- n + 1
  }
  unname(split(text, group))
}

check_texts <- function(x, arg = caller_arg(x), error_call = caller_env()) {
  if (!is.character(x) || length(x) == 0) {
    cli::cli_abort("{.arg {arg}} must be a character vector, not {.obj_type_friendly {x}}.", call = error_call)
  }
  bad <- which(is.na(x) | !nzchar(x))
  if (length(bad)) {
    cli::cli_abort("{.arg {arg}} cannot have missing or empty strings: see {cli::qty(length(bad))}position{?s} {bad}.", call = error_call)
  }
}
