# Generates functions that are also written by hand, and compares their requests:
# Rscript data-raw/generator/test-render.R
source("data-raw/generator/spec.R")
source("data-raw/generator/render.R")
pkgload::load_all(quiet = TRUE)
Sys.setenv(MISTRAL_API_KEY = "not-a-real-key")

group <- yaml::yaml.load('
file: files
title: Files
class: gagnant_file
description: Files.
examples: file_list()
parameters:
  file_id: {name: file, object: gagnant_file, text: A file.}
  search: {text: Text.}
  purpose: {text: Purpose.}
  source: {text: Source.}
  sample_type: {text: Type.}
  mimetypes: {text: Types.}
omit: [include_total]
functions:
  file_list: {id: files_api_routes_list_files, text: lists.}
  file_get: {id: files_api_routes_retrieve_file, text: gets.}
  file_delete: {id: files_api_routes_delete_file, text: deletes.}
')
generated <- new.env(parent = asNamespace("gagnant"))
eval(parse(text = render_group(group, read_operations("data-raw/openapi.yaml"))), generated)

file <- structure(list(id = "a/b"), class = "gagnant_file")
sent <- function(f, ...) {
  log <- character()
  httr2::with_mocked_responses(function(req) {
    log <<- c(log, paste(httr2::req_get_method(req), req$url))
    page <- if (grepl("page=0", req$url)) '[{"id": "1", "filename": "a"}, {"id": "2"}]' else "[]"
    httr2::response(200, headers = "Content-Type: application/json", body = charToRaw(paste0('{"id": "1", "data": ', page, "}")))
  }, list(value = f(...), log = log)) -> out
  out$log <- log
  out
}
for (case in list(
  list("file_get", file), list("file_get", "x"), list("file_delete", file),
  list("file_list", max = 2, purpose = c("ocr", "batch"))
)) {
  new <- do.call(sent, c(list(generated[[case[[1]]]]), case[-1]))
  old <- do.call(sent, c(list(getExportedValue("gagnant", case[[1]])), case[-1]))
  parts <- function(url) sort(strsplit(url, "[?&]")[[1]])
  if (!identical(lapply(new$log, parts), lapply(old$log, parts))) {
    stop(case[[1]], " sends other requests.\nGenerated: ", paste(new$log, collapse = "\n"), "\nBy hand: ", paste(old$log, collapse = "\n"))
  }
  if (is.data.frame(new$value)) stopifnot(identical(new$value$id, old$value$id)) else stopifnot(identical(unclass(new$value), unclass(old$value)))
}

# what the generator cannot do is an error
fails <- function(id, pattern) {
  group$functions <- list(f = list(id = id, text = "x"))
  message <- tryCatch({ render_group(group, ops); "" }, error = conditionMessage)
  if (!grepl(pattern, message)) stop("Expected an error about ", pattern, ", not: ", message)
}
ops <- read_operations("data-raw/openapi.yaml")
fails("files_api_routes_upload_file", "by hand")
fails("chat_completion_v1_chat_completions_post", "by hand")
fails("nope", "no operation")
fails("prompts_get", "has no description")
cat("Generated functions send the same requests as the handwritten ones.\n")
