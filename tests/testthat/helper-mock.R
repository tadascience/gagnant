# Answers requests in order, and records them. Nothing reaches the network:
# a request without an answer is an error.
local_api <- function(..., key = "not-a-real-key", env = parent.frame()) {
  answers <- list(...)
  log <- new.env()
  log$requests <- list()

  withr::local_envvar(MISTRAL_API_KEY = key, .local_envir = env)
  httr2::local_mocked_responses(function(req) {
    log$requests <- c(log$requests, list(req))
    n <- length(log$requests)
    if (n > length(answers)) stop("Unexpected request: ", req$method, " ", req$url)
    answers[[n]]
  }, env = env)
  log
}

json <- function(body, status = 200) {
  body <- jsonlite::toJSON(body, auto_unbox = TRUE, null = "null", digits = NA)
  httr2::response(
    status_code = status,
    headers = "Content-Type: application/json",
    body = charToRaw(enc2utf8(as.character(body)))
  )
}

sent <- function(log) {
  vapply(log$requests, function(req) {
    paste(httr2::req_get_method(req), sub("https://api.mistral.ai", "", req$url, fixed = TRUE))
  }, "")
}

file_body <- function(id = "file-1", ...) {
  list(id = id, object = "file", bytes = 1200, created_at = 1759500189, filename = "a.pdf", purpose = "ocr", ...)
}

# The base64 is the start of a PNG file.
ocr_body <- function(image = "data:image/png;base64,iVBORw0KGgo=") {
  list(
    pages = list(
      list(
        index = 0, markdown = "# Title\n\nFirst page", images = list(), header = "Top",
        dimensions = list(dpi = 200, height = 2200, width = 1700)
      ),
      list(
        index = 1, markdown = "Before\n\n[tbl-0.md](tbl-0.md)\n\n![img-0.png](img-0.png)",
        images = list(list(id = "img-0.png", image_base64 = image)),
        tables = list(list(id = "tbl-0.md", content = "| a \\1 |", format = "markdown")),
        dimensions = NULL
      )
    ),
    model = "mistral-ocr-test",
    usage_info = list(pages_processed = 2),
    new_field = "kept"
  )
}

ocr_result <- function(...) {
  resp_ocr(json(ocr_body(...)), source = "a.pdf")
}

local_pdf <- function(env = parent.frame()) {
  withr::local_tempfile(lines = "%PDF-1.4", fileext = ".pdf", .local_envir = env)
}

req_body <- function(req) {
  as.character(jsonlite::toJSON(req$body$data, auto_unbox = TRUE))
}
