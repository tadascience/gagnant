# Says what changed between two versions of the API spec, in Markdown. Prints nothing
# when no operation changed.
#
#   Rscript data-raw/generator/changes.R data-raw/openapi.yaml new.yaml
source("data-raw/generator/spec.R")

describe_changes <- function(old, new, overrides = "data-raw/generator/overrides.yml") {
  used <- unlist(lapply(yaml::read_yaml(overrides), function(g) lapply(g$functions, `[[`, "id")))
  key <- function(ops) paste0(ops$method, " ", ops$path, ifelse(is.na(ops$variant), "", paste0("#", ops$variant)))
  line <- function(ops) sprintf("- `%s`%s", key(ops), ifelse(ops$id %in% used, " (generated)", ""))
  section <- function(title, lines) if (length(lines)) c(paste("##", title), "", lines, "")
  a <- key(old)
  b <- key(new)

  details <- unlist(lapply(intersect(a, b), function(k) {
    found <- compare_operation(old[a == k, ], new[b == k, ])
    if (length(found)) c(line(new[b == k, ]), paste0("  - ", found))
  }))
  c(
    section("Removed", line(old[!a %in% b, ])),
    section("New", line(new[!b %in% a, ])),
    section("Changed", details)
  )
}

compare_operation <- function(x, y) {
  fields <- function(op) {
    all <- rbind(op$params[[1]], op$body[[1]])
    all$key <- paste(all$where, all$name)
    all
  }
  names_of <- function(table) {
    if (nrow(table)) paste0("`", table$name, "`", ifelse(table$required, " (required)", ""), collapse = ", ")
  }
  p <- fields(x)
  q <- fields(y)
  out <- c(
    if (!x$deprecated && y$deprecated) "now deprecated",
    if (x$deprecated && !y$deprecated) "no longer deprecated",
    prefixed("new: ", names_of(q[!q$key %in% p$key, ])),
    prefixed("removed: ", names_of(p[!p$key %in% q$key, ])),
    if (!identical(x$response, y$response)) sprintf("response: `%s`, was `%s`", y$response, x$response),
    if (!identical(x$items, y$items) || !identical(x$pagination, y$pagination)) "the list or its pages are different"
  )
  for (k in intersect(p$key, q$key)) {
    i <- as.list(p[p$key == k, ])
    j <- as.list(q[q$key == k, ])
    changes <- c(
      if (i$type != j$type) sprintf("type `%s`, was `%s`", j$type, i$type),
      if (!i$required && j$required) "now required",
      if (i$required && !j$required) "no longer required",
      if (!identical(i$default, j$default)) {
        sprintf("default `%s`, was `%s`", values(j$default[[1]]) %||% "none", values(i$default[[1]]) %||% "none")
      },
      prefixed("new values ", values(setdiff(j$enum[[1]], i$enum[[1]]))),
      prefixed("removed values ", values(setdiff(i$enum[[1]], j$enum[[1]])))
    )
    if (length(changes)) out <- c(out, sprintf("`%s`: %s", i$name, paste(changes, collapse = "; ")))
  }
  out
}

values <- function(x) if (length(x)) paste(unlist(x), collapse = ", ")
prefixed <- function(prefix, x) if (!is.null(x)) paste0(prefix, x)

if (sys.nframe() == 0) {
  args <- commandArgs(TRUE)
  out <- describe_changes(read_operations(args[[1]]), read_operations(args[[2]]))
  if (length(out)) writeLines(enc2utf8(out), useBytes = TRUE)
}
