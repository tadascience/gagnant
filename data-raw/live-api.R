# Checks gagnant against the real API. It costs money and uploads files, so
# tests and CI never run it. From the root of the package:
#
#   Rscript data-raw/live-api.R path/to/a/short.pdf
#
# Give a document of a few pages that can be sent to Mistral, with a figure.

path <- commandArgs(trailingOnly = TRUE)
stopifnot("Give the path of one document" = length(path) == 1, file.exists(path))
devtools::load_all(quiet = TRUE)

message("models()")
stopifnot("mistral-ocr-latest" %in% unlist(lapply(models()$model, function(m) c(m$id, m$aliases))))

message("ocr() on a path: the first page is page 1, and nothing stays")
before <- file_list(purpose = "ocr")$id
doc <- ocr(path, pages = 1, include_image_base64 = TRUE)
print(doc)
print(ocr_pages(doc))
stopifnot(identical(ocr_pages(doc)$page, 1L))
stopifnot(setequal(file_list(purpose = "ocr")$id, before))

message("files")
file <- file_upload(path)
local({
  on.exit(file_delete(file))
  stopifnot(file$id %in% file_list(purpose = "ocr")$id)
  stopifnot(identical(file_get(file)$id, file$id))
  copy <- file_download(file, tempfile())
  stopifnot(identical(unname(tools::md5sum(copy)), unname(tools::md5sum(path))))

  signed <- file_url(file, expiry = 1)
  stopifnot(length(ocr(signed, pages = 1)$pages) == 1)
  print(ocr(file, pages = 1, table_format = "html"))
})

message("errors")
cnd <- tryCatch(file_get("497f6eca-6276-4993-bfeb-53cbbbba6f09"), gagnant_error_http = identity)
print(cnd)
stopifnot(inherits(cnd, "gagnant_error_http"), !is.null(cnd$api_message))
message("All good")
