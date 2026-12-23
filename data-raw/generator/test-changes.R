# Rscript data-raw/generator/test-changes.R
source("data-raw/generator/changes.R")
old <- yaml::read_yaml("data-raw/openapi.yaml")
read <- function(spec) {
  path <- tempfile(fileext = ".json")
  jsonlite::write_json(spec, path, auto_unbox = TRUE, null = "null", digits = NA)
  read_operations(path)
}
old$paths <- old$paths[c("/v1/files", "/v2/prompts", "/v1/embeddings")]
new <- old
new$paths[["/v1/embeddings"]] <- NULL
new$paths[["/v3/prompts"]]$get <- old$paths[["/v1/files"]]$get
get <- old$paths[["/v2/prompts"]]$get
get$deprecated <- TRUE
get$parameters[[1]]$schema <- list(type = "string", default = "ten")
get$parameters <- c(get$parameters, list(list(name = "color", `in` = "query", required = TRUE, schema = list(type = "string"))))
new$paths[["/v2/prompts"]]$get <- get

stopifnot(length(describe_changes(read(old), read(old))) == 0)
out <- describe_changes(read(old), read(new))
expected <- c(
  "## Removed", "", "- `POST /v1/embeddings`", "",
  "## New", "", "- `GET /v3/prompts`", "",
  "## Changed", "", "- `GET /v2/prompts` (generated)", "  - now deprecated", "  - new: `color` (required)",
  "  - `pageSize`: type `string`, was `integer`; default `ten`, was `none`", ""
)
if (!identical(out, expected)) {
  writeLines(out)
  stop("These are not the expected changes")
}
cat("The changes are described as expected.\n")
