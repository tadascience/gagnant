# Checks the parser on the pinned spec: Rscript data-raw/generator/test-spec.R
source("data-raw/generator/spec.R")
ops <- read_operations("data-raw/openapi.yaml")
get <- function(method, path, variant = NA) {
  out <- ops[ops$method == method & ops$path == path & ops$variant %in% variant, ]
  stopifnot(nrow(out) == 1)
  as.list(out)
}
field <- function(table, name) as.list(table[[1]][table[[1]]$name == name, ])

stopifnot(
  # every operation of the spec, once
  nrow(ops) == sum(grepl("^    (get|post|put|patch|delete):$", readLines("data-raw/openapi.yaml"))),
  !anyNA(ops$id), !anyDuplicated(ops$id),
  !anyNA(ops$tag),
  # paths have no suffix, and it is not lost
  !any(grepl("#", ops$path)),
  "stream" %in% ops$variant,
  # each parameter of a path is described
  all(mapply(function(path, params) {
    setequal(regmatches(path, gregexpr("(?<=\\{)[^}]+", path, perl = TRUE))[[1]], params$name[params$where == "path"])
  }, ops$path, ops$params))
)

files <- get("GET", "/v1/files")
stopifnot(
  files$items == "data", files$pagination == "page",
  field(files$params, "page_size")$default[[1]] == 100,
  field(files$params, "purpose")$type == "enum", "ocr" %in% field(files$params, "purpose")$enum[[1]]
)
stopifnot(get("POST", "/v1/files")$body_type == "multipart/form-data")
stopifnot(get("GET", "/v1/files/{file_id}/content")$response_type == "application/octet-stream")

chat <- get("POST", "/v1/chat/completions")
stopifnot(chat$streams, field(chat$body, "messages")$required, !field(chat$body, "temperature")$required)

prompt <- get("POST", "/v2/prompts")
stopifnot(
  prompt$body_kind == "object", prompt$response == "Prompt", is.na(prompt$items),
  prompt$body[[1]]$name[prompt$body[[1]]$required] == c("name", "definition"),
  get("GET", "/v2/prompts")$pagination == "token"
)
# unions, `allOf`, and items that are nested
stopifnot(
  "inputs" %in% get("POST", "/v1/conversations")$body[[1]]$name,
  get("GET", "/v1/observability/pipelines")$items == "pipelines/results",
  get("GET", "/v1/observability/pipelines")$pagination == "page"
)
cat("The parser is right about", nrow(ops), "operations.\n")
