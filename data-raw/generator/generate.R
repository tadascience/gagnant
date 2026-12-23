# Writes R/generated-*.R from the API spec. From the root of the package:
#
#   Rscript data-raw/generator/generate.R
#   Rscript -e 'devtools::document()'
#
# With `--check`, writes nothing, and fails when a file is out of date.
source("data-raw/generator/spec.R")
source("data-raw/generator/render.R")
check <- "--check" %in% commandArgs(TRUE)

ops <- read_operations("data-raw/openapi.yaml")
groups <- yaml::read_yaml("data-raw/generator/overrides.yml")
paths <- file.path("R", paste0("generated-", vapply(groups, `[[`, "", "file"), ".R"))
code <- lapply(groups, render_group, ops = ops)

stale <- setdiff(Sys.glob("R/generated-*.R"), paths)
changed <- paths[!mapply(function(path, new) {
  file.exists(path) && identical(paste(readLines(path, encoding = "UTF-8"), collapse = "\n"), enc2utf8(new))
}, paths, code)]

if (check) {
  if (length(c(stale, changed))) stop("Out of date, run data-raw/generator/generate.R: ", paste(c(stale, changed), collapse = ", "))
  cat("The", length(paths), "generated files are up to date.\n")
} else {
  for (i in match(changed, paths)) writeLines(enc2utf8(code[[i]]), paths[[i]], useBytes = TRUE)
  cat("Written:", if (length(changed)) paste(changed, collapse = ", ") else "nothing new", "\n")
  if (length(stale)) cat("No longer generated, to delete:", paste(stale, collapse = ", "), "\n")
}
