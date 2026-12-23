# Refreshes the pinned OpenAPI spec of the Mistral AI API. From the root of
# the package:
#
#   Rscript data-raw/update-openapi.R
#
# Then review the changes with `git diff --stat data-raw/openapi.yaml`.

url  <- "https://docs.mistral.ai/openapi.yaml"
dest <- file.path("data-raw", "openapi.yaml")
stopifnot("Run this from the root of the package" = file.exists("DESCRIPTION"))

# Download next to the pinned file, so that a failure leaves it untouched.
tmp <- tempfile("openapi-", tmpdir = "data-raw", fileext = ".yaml")
tryCatch({
  utils::download.file(url, tmp, mode = "wb", quiet = TRUE)
  if (!grepl("^openapi: ", readLines(tmp, n = 1L))) {
    stop("This is not an OpenAPI document: ", url)
  }

  if (identical(unname(tools::md5sum(tmp)), unname(tools::md5sum(dest)))) {
    message("No change in ", dest)
  } else {
    file.copy(tmp, dest, overwrite = TRUE)
    message("Updated ", dest)
  }
}, finally = unlink(tmp))
