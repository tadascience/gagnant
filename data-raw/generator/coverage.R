# Writes the article that shows which parts of the API are covered.
#
#   Rscript data-raw/generator/coverage.R
#
# With `--check`, writes nothing, and fails when the article is out of date.
source("data-raw/generator/spec.R")
check <- "--check" %in% commandArgs(TRUE)
target <- "vignettes/articles/coverage.Rmd"

ops <- read_operations("data-raw/openapi.yaml")
# the variants of an operation, such as the one that streams, count as one
ops$key <- paste(ops$method, ops$path)
ops <- ops[!duplicated(ops$key), ]
exported <- sub("^export\\((.*)\\)$", "\\1", grep("^export\\(", readLines("NAMESPACE"), value = TRUE))

all_ids <- read_operations("data-raw/openapi.yaml")
generated <- unlist(lapply(yaml::read_yaml("data-raw/generator/overrides.yml"), function(g) {
  lapply(g$functions, function(f) with(all_ids[all_ids$id == f$id, ], paste(method, path)))
}))
parts <- yaml::read_yaml("data-raw/generator/coverage.yml")
handwritten <- unlist(lapply(parts, function(p) {
  unlist(lapply(names(p$functions), function(f) stats::setNames(p$functions[[f]], rep(f, length(p$functions[[f]])))))
}))
used <- c(handwritten, generated)
if (length(bad <- setdiff(used, ops$key))) stop("Not in the spec: ", paste(bad, collapse = ", "))
if (length(bad <- setdiff(names(used), exported))) stop("Not exported: ", paste(bad, collapse = ", "))

part_of <- vapply(ops$path, function(path) {
  c(which(vapply(parts, function(p) grepl(p$path, path), NA)), NA)[[1]]
}, 0L)
if (anyNA(part_of)) stop("In no part of coverage.yml: ", paste(unique(ops$path[is.na(part_of)]), collapse = ", "))

rows <- lapply(seq_along(parts), function(i) {
  keys <- ops$key[part_of == i]
  functions <- unique(names(used)[used %in% keys])
  list(
    covered = length(functions) > 0,
    line = sprintf(
      "| %s | %s | %d of %d | %s |", parts[[i]]$part, paste0("`", functions, "()`", collapse = ", "),
      sum(keys %in% used), length(keys), parts[[i]]$note %||% ""
    ),
    missing = sprintf("| %s | %d | %s |", parts[[i]]$part, length(keys), parts[[i]]$note %||% "")
  )
})
covered <- vapply(rows, `[[`, NA, "covered")
elsewhere <- sum(part_of %in% which(!covered))
new <- c(
  "---", "title: \"What is covered\"", "---", "",
  "<!-- Written by data-raw/generator/coverage.R: do not edit by hand. -->", "",
  sprintf(
    "The Mistral API has %d operations, and gagnant has functions for %d of them. An operation is a method and a path, such as `POST /v1/ocr`.",
    nrow(ops), sum(ops$key %in% used)
  ), "",
  sprintf(
    "Of the %d others, %d are in parts of the API that have no functions, and %d are left out of the parts that have some.",
    sum(!ops$key %in% used), elsewhere, sum(!ops$key %in% used) - elsewhere
  ), "",
  "## Covered", "",
  "| Part of the API | Functions | Operations | Left out |", "|---|---|---|---|",
  vapply(rows[covered], `[[`, "", "line"), "",
  "Other functions work on the results, such as `ocr_pages()`, or combine several operations, such as `batch_wait()`.", "",
  "## Not covered", "",
  "| Part of the API | Operations | Note |", "|---|---|---|",
  vapply(rows[!covered], `[[`, "", "missing"), "",
  "## Addresses in the European Union and the United States", "",
  "gagnant sends its requests to `api.mistral.ai`. Mistral also has [addresses that process requests in the European Union or in the United States](https://docs.mistral.ai/inference/regional-inference), which gagnant cannot use yet. See [where your data goes](your-data.html).", "",
  "## Something is missing", "",
  "If you need one of these, [open an issue](https://github.com/tadascience/gagnant/issues)."
)
if (check) {
  if (!file.exists(target) || !identical(readLines(target, encoding = "UTF-8"), enc2utf8(new))) {
    stop("Out of date, run data-raw/generator/coverage.R: ", target)
  }
  cat("The coverage table is up to date.\n")
} else {
  writeLines(enc2utf8(new), target, useBytes = TRUE)
  cat("Written:", target, "\n")
}
