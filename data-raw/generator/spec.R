# Reads the OpenAPI spec into one row per operation. Needs yaml and tibble.
#
#   source("data-raw/generator/spec.R")
#   ops <- read_operations("data-raw/openapi.yaml")

`%||%` <- function(x, y) if (is.null(x)) y else x

read_operations <- function(path) {
  # `y`, `n`, `on` and `off` are text in the spec, not TRUE and FALSE
  spec <- yaml::read_yaml(path, handlers = list(
    "bool#yes" = function(x) if (tolower(x) == "true") TRUE else x,
    "bool#no" = function(x) if (tolower(x) == "false") FALSE else x,
    # some limits are larger than the integers of R
    "int" = function(x) if (abs(as.numeric(x)) > .Machine$integer.max) as.numeric(x) else as.integer(x)
  ))
  methods <- c("get", "post", "put", "patch", "delete")
  rows <- list()
  for (full in names(spec$paths)) {
    for (method in intersect(names(spec$paths[[full]]), methods)) {
      rows[[length(rows) + 1]] <- operation(spec, full, method)
    }
  }
  do.call(rbind, rows)
}

operation <- function(spec, full, method) {
  op <- spec$paths[[full]][[method]]
  params <- lapply(op$parameters, resolve, spec = spec)
  sent <- body_info(spec, op$requestBody)
  reply <- response_info(spec, op$responses)

  pages <- pagination(params, reply$fields)

  tibble::tibble(
    id = op$operationId,
    tag = (op$tags %||% NA_character_)[[1]],
    method = toupper(method),
    # the same path can be there several times, with a different suffix
    path = sub("#.*$", "", full),
    variant = if (grepl("#", full)) sub("^.*#", "", full) else NA_character_,
    summary = op$summary %||% NA_character_,
    description = op$description %||% NA_character_,
    deprecated = isTRUE(op$deprecated),
    params = list(field_table(spec, params)),
    body_type = sent$type,
    body_kind = sent$kind,
    body = list(sent$fields),
    response_type = reply$type,
    response = reply$schema,
    streams = reply$streams,
    # the field with the items, for a list, and the fields of an item
    items = reply$items,
    item_fields = list(reply$item_fields),
    next_field = reply$next_field,
    pagination = pages
  )
}

resolve <- function(x, spec) {
  while (!is.null(x[["$ref"]])) {
    keys <- strsplit(sub("^#/", "", x[["$ref"]]), "/", fixed = TRUE)[[1]]
    x <- spec
    for (key in gsub("~1", "/", keys, fixed = TRUE)) x <- x[[key]]
  }
  x
}

ref_name <- function(schema) {
  if (is.null(schema[["$ref"]])) NA_character_ else basename(schema[["$ref"]])
}

# Without the alternative `null`, and without a union of one.
alternatives <- function(schema) {
  all <- schema$anyOf %||% schema$oneOf
  Filter(function(x) !identical(x$type, "null"), all)
}

simplify <- function(spec, schema) {
  schema <- resolve(schema, spec)
  while (length(alternatives(schema)) == 1) schema <- resolve(alternatives(schema)[[1]], spec)
  if (!is.null(schema$allOf)) schema <- merge_all(spec, schema)
  schema
}

# `allOf`: an object with the fields of all of them.
merge_all <- function(spec, schema) {
  parts <- c(lapply(schema$allOf, simplify, spec = spec), list(schema[setdiff(names(schema), "allOf")]))
  out <- list(type = "object")
  for (part in parts) {
    # one of several objects: any of their fields
    for (option in c(list(part), lapply(alternatives(part), simplify, spec = spec))) {
      out$properties[names(option$properties)] <- option$properties
    }
    out$required <- union(out$required, unlist(part$required))
  }
  out
}

type_name <- function(spec, schema) {
  if (length(schema) == 0) return("any")
  ref <- ref_name(schema)
  target <- resolve(schema, spec)
  if (!is.null(target$enum)) return("enum")
  options <- alternatives(target)
  if (length(options)) {
    return(paste(unique(vapply(options, type_name, "", spec = spec)), collapse = " | "))
  }
  type <- setdiff(unlist(target$type), "null")
  if (identical(target$format, "date-time")) return("time")
  if (identical(type, "array")) return(paste0("[", type_name(spec, target$items), "]"))
  if (!is.na(ref) && (identical(type, "object") || length(type) == 0)) return(ref)
  if (length(type) == 0) "any" else paste(type, collapse = " | ")
}

# One row per parameter, or per field of a body.
field_table <- function(spec, params) {
  rows <- lapply(params, function(x) {
    schema <- simplify(spec, x$schema)
    default <- x$schema$default %||% schema$default
    tibble::tibble(
      name = x$name,
      where = x$`in`,
      required = isTRUE(x$required),
      type = type_name(spec, x$schema),
      default = list(default),
      enum = list(as.character(unlist(schema$enum))),
      description = x$description %||% x$schema$description %||% schema$description %||% NA_character_
    )
  })
  if (length(rows)) return(do.call(rbind, rows))
  tibble::tibble(
    name = character(), where = character(), required = logical(), type = character(),
    default = list(), enum = list(), description = character()
  )
}

as_params <- function(schema) {
  lapply(names(schema$properties), function(name) {
    list(name = name, `in` = "body", required = name %in% unlist(schema$required), schema = schema$properties[[name]])
  })
}

# The kinds of body: "object"; "union", when it is one of several objects, with all of
# their fields; and "other", such as an array, which has no fields.
body_info <- function(spec, body) {
  body <- resolve(body, spec)
  if (is.null(body)) return(list(type = NA_character_, kind = NA_character_, fields = field_table(spec, list())))
  types <- names(body$content)
  type <- if ("application/json" %in% types) "application/json" else types[[1]]
  schema <- simplify(spec, body$content[[type]]$schema)

  options <- lapply(alternatives(schema), simplify, spec = spec)
  if (length(options) && all(vapply(options, function(x) !is.null(x$properties), NA))) {
    params <- unlist(lapply(options, as_params), recursive = FALSE)
    names <- vapply(params, `[[`, "", "name")
    everywhere <- Reduce(intersect, lapply(options, function(x) unlist(x$required)))
    params <- lapply(params[!duplicated(names)], function(x) { x$required <- x$name %in% everywhere; x })
    return(list(type = type, kind = "union", fields = field_table(spec, params)))
  }
  kind <- if (is.null(schema$properties)) "other" else "object"
  list(type = type, kind = kind, fields = field_table(spec, as_params(schema)))
}

response_info <- function(spec, responses) {
  ok <- responses[grepl("^2", names(responses))]
  content <- unlist(lapply(unname(ok), function(x) resolve(x, spec)$content), recursive = FALSE)
  types <- names(content)
  type <- c(intersect("application/json", types), types, NA_character_)[[1]]
  schema <- if (is.na(type)) NULL else content[[type]]$schema
  target <- if (length(schema)) simplify(spec, schema)

  items <- find_items(spec, target)
  fields <- field_names(spec, target)

  list(
    type = type,
    schema = if (length(schema)) type_name(spec, schema) else NA_character_,
    streams = "text/event-stream" %in% types,
    items = items,
    item_fields = field_table(spec, as_params(item_schema(spec, target, items))),
    fields = fields,
    next_field = c(grep(next_name, fields, ignore.case = TRUE, value = TRUE), NA_character_)[[1]]
  )
}

# Where the items of a list are: "data", or "pipelines/results" when they are nested,
# or "." when the response is an array. NA when this is not a list.
find_items <- function(spec, schema) {
  if (identical(schema$type, "array")) return(".")
  properties <- lapply(schema$properties, simplify, spec = spec)
  is_array <- vapply(properties, function(x) identical(x$type, "array"), NA)
  if (length(properties) == 1 && !is_array) {
    inside <- find_items(spec, properties[[1]])
    return(if (is.na(inside)) NA_character_ else paste0(names(properties), "/", inside))
  }
  paging <- "^(object|total.*|page|page_?size|count|limit|offset|has_?more|pagination|next|previous|cursor|(next|previous|prev)_?(page_?token|cursor|page))$"
  if (sum(is_array) == 1 && all(grepl(paging, names(properties)[!is_array], ignore.case = TRUE))) {
    names(properties)[is_array]
  } else {
    NA_character_
  }
}

field_names <- function(spec, schema) {
  inside <- lapply(schema$properties, simplify, spec = spec)
  c(names(schema$properties), if (length(inside) == 1) names(inside[[1]]$properties))
}

item_schema <- function(spec, schema, items) {
  if (is.na(items)) return(NULL)
  for (name in setdiff(strsplit(items, "/", fixed = TRUE)[[1]], ".")) {
    schema <- simplify(spec, schema$properties[[name]])
  }
  simplify(spec, schema$items)
}

next_name <- "^next_?(page_?token|cursor|page)$"

# How to get the next page: "token", with a token or a cursor from the last one;
# "page", with its number; "offset"; or NA.
pagination <- function(params, fields) {
  query <- vapply(Filter(function(x) identical(x$`in`, "query"), params), `[[`, "", "name")
  next_field <- grep(next_name, fields, ignore.case = TRUE, value = TRUE)
  if (length(next_field) && any(grepl("(cursor|page_?token)$", query, ignore.case = TRUE))) return("token")
  if ("page" %in% query) return("page")
  if ("offset" %in% query) return("offset")
  NA_character_
}
