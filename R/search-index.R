#' Search in many documents
#'
#' @description
#' A search index keeps the text of documents at Mistral, and finds the passages that
#' answer a question. It does not need a conversation, unlike a [library][libraries].
#'
#' **Experimental**: Mistral presents this part of its API as a public preview.
#'
#' * `index_create()` creates an index, and waits until it is ready.
#' * `index_add()` adds documents. The text is cut in passages, and their
#'   [embeddings()] are computed, which costs tokens.
#' * `index_search()` finds passages, with their document and their page.
#' * `index_list()` lists the indexes, and `index_get()` retrieves one.
#' * `index_remove()` removes documents.
#' * `index_delete()` deletes an index, with all its documents.
#'
#' @section What Mistral keeps:
#' The text of the documents stays on Mistral's servers until you delete it.
#' `index_delete()` cannot be undone.
#'
#' @section Filters:
#' With a named list, such as `list(year = 2014, topic = c("size", "diet"))`, all the
#' fields must have one of these values. The names are `page`, or some of the `fields`
#' of the index. For more, such as a range, give a filter as in the
#' [API](https://docs.mistral.ai/studio/search/search-index/basic-operations), such as
#' `list(type = "range", field = "year", gte = 2014)`.
#'
#' @param name The name: at most 32 lowercase letters, digits and `_`.
#' @param fields For `index_create()`, the fields of the documents that can be used in
#'   a filter: a named vector of types, such as `c(year = "int", topic = "keyword")`.
#'   For `index_add()`, their values: a data frame with one row per document.
#' @param model,dimension The model for the [embeddings()], and their size.
#' @param index An index, from `index_create()` or from the `index` column of
#'   `index_list()`. Its name also works.
#' @param documents The documents: a result of [ocr()], a list of them, or a character
#'   vector of texts. The names identify the documents: they are needed for texts, and
#'   the default for a result of [ocr()] is its file. A document that is already in the
#'   index is replaced.
#' @param size Maximum number of characters in a passage. A passage is never on several
#'   pages.
#' @param query What to look for, as a string.
#' @param n Maximum number of passages, at most 100.
#' @param method How to search: by meaning, by words, or both.
#' @param filter Only search in some documents or pages. See the section below.
#' @param document_id Identifiers of documents, from `index_add()` or
#'   `index_search()`.
#' @param timeout Maximum time to wait, in seconds.
#' @param max Maximum number of indexes to list.
#' @param ... These dots are for future extensions and must be empty.
#'
#' @return
#' * `index_create()` and `index_get()`: a `gagnant_index` object, a list with the
#'   fields that the API returned.
#' * `index_add()`: a tibble with one row per document, and the columns `document`,
#'   `document_id` and `passages`, invisibly.
#' * `index_search()`: a tibble with one row per passage, the best first, and the
#'   columns `document`, `page`, `text`, `score`, `document_id` and `passage`, which
#'   holds all the fields that the API returned.
#' * `index_list()`: a tibble. The `index` column holds the objects.
#' * `index_remove()` and `index_delete()`: `NULL`, invisibly.
#'
#' @name search_index
#' @examples
#' \dontrun{
#' files <- list.files("penguins", full.names = TRUE)
#' docs <- lapply(files, ocr)
#'
#' index <- index_create("penguins")
#' index_add(index, docs)
#'
#' found <- index_search(index, "What do chinstrap penguins eat?", n = 5)
#' found[c("document", "page", "text")]
#'
#' # answer from these passages
#' chat_complete(
#'   paste0("[", found$document, ", page ", found$page, "]\n", found$text, collapse = "\n\n"),
#'   "What do chinstrap penguins eat? Give the document and the page."
#' )
#'
#' index_delete(index)
#' }
NULL

#' @rdname search_index
#' @export
index_create <- function(name,
                         ...,
                         fields = NULL,
                         model = "mistral-embed",
                         dimension = 1024,
                         timeout = 120) {
  check_dots_empty()
  check_string(name)
  check_string(model)
  check_seconds(timeout)
  if (!is_scalar_integerish(dimension, finite = TRUE) || dimension < 1) {
    cli::cli_abort("{.arg dimension} must be a whole number, at least 1.")
  }
  if (!is.null(fields) && (!is.character(fields) || !is_named(fields))) {
    cli::cli_abort("{.arg fields} must be a named vector of types, such as {.code c(year = \"int\")}.")
  }
  body <- list(
    name = name,
    schema = list(
      document_fields = named_list(lapply(as.list(fields), function(type) list(type = type, indexed = TRUE))),
      chunk_fields = list(page = list(type = "int", indexed = TRUE))
    ),
    config = list(embedding = list(type = "mistral", name = model, dimensions = as.integer(dimension)))
  )
  index <- resp_object(call_api("POST", index_path(), body = body, repeatable = FALSE), "gagnant_index")
  wait_index(index, timeout)
}

index_path <- function(...) {
  c("v1", "context", "search-indexes", ...)
}

named_list <- function(x) {
  if (length(x)) x else set_names(list(), character())
}

wait_index <- function(index, timeout, interval = 1, error_call = caller_env()) {
  start <- Sys.time()
  while (identical(index$status, "provisioning")) {
    if (as.numeric(Sys.time() - start, units = "secs") >= timeout) {
      cli::cli_abort(
        c(
          "The index {.val {index$name}} is not ready after {timeout} second{?s}.",
          i = "It may be ready later: see its {.field status} with {.fn index_get}."
        ),
        class = c("gagnant_error_timeout", "gagnant_error"), call = error_call
      )
    }
    Sys.sleep(interval)
    index <- index_get(index)
  }
  if (!identical(index$status, "ready")) {
    cli::cli_abort(
      c("The index {.val {index$name}} is not ready: its status is {.val {index$status}}.", x = index$status_message),
      class = "gagnant_error", call = error_call
    )
  }
  index
}

# The API identifies an index by its name.
index_name <- function(index, error_call = caller_env()) {
  if (inherits(index, "gagnant_index")) index <- index[["name"]]
  if (!is_string(index) || is.na(index) || !nzchar(index)) {
    cli::cli_abort("{.arg index} must be an index from {.fn index_create}, or its name, not {.obj_type_friendly {index}}.", call = error_call)
  }
  index
}

#' @rdname search_index
#' @export
index_get <- function(index) {
  resp_object(call_api("GET", index_path(index_name(index))), "gagnant_index")
}

#' @rdname search_index
#' @export
index_list <- function(max = Inf) {
  list_api(
    index_path(),
    items = "data",
    pages = list(type = "token", size = "page_size", at = "page_token", after = "next_page_token"),
    columns = c(name = "character", status = "character", created_at = "time"),
    class = "gagnant_index", max = max
  )
}

#' @rdname search_index
#' @export
index_add <- function(index, documents, ..., fields = NULL, size = 2000) {
  check_dots_empty()
  index_name(index)
  if (!is_scalar_integerish(size, finite = TRUE) || size < 100) {
    cli::cli_abort("{.arg size} must be a whole number, at least 100.")
  }
  documents <- as_index_documents(documents)
  if (!is.null(fields) && (!is.data.frame(fields) || nrow(fields) != length(documents))) {
    cli::cli_abort("{.arg fields} must be a data frame with one row per document: {length(documents)}.")
  }
  passages <- lapply(documents, cut_passages, size = size)
  empty <- vapply(passages, nrow, 0L) == 0
  if (any(empty)) cli::cli_abort("These documents have no text: {.val {names(documents)[empty]}}.")
  long <- vapply(passages, nrow, 0L) > 1000
  if (any(long)) {
    cli::cli_abort("At most 1,000 passages are possible in a document. Increase {.arg size} for {.val {names(documents)[long]}}.")
  }

  # the embeddings must be the ones that the index was made for
  if (is_string(index)) index <- index_get(index)
  model <- index$config$embedding
  added <- list()
  for (i in seq_along(documents)) {
    name <- names(documents)[[i]]
    chunks <- passages[[i]]
    vectors <- embeddings(chunks$text, model = model$name, dimension = if (model$name != "mistral-embed") model$dimensions)
    row <- if (!is.null(fields)) compact(lapply(as.list(fields[i, , drop = FALSE]), index_value))
    document <- c(list(source_id = name), row, list(chunks = lapply(seq_len(nrow(chunks)), function(j) {
      compact(list(
        locator = paste0("char:", chunks$start[[j]], "-", chunks$end[[j]]),
        start_offset = chunks$start[[j]],
        end_offset = chunks$end[[j]],
        content = chunks$text[[j]],
        content_embedding = as.list(vectors[j, ]),
        page = if (!is.na(chunks$page[[j]])) chunks$page[[j]]
      ))
    })))
    resp <- call_api("POST", index_path(index$name, "documents"), body = list(documents = list(document)))
    result <- httr2::resp_body_json(resp)$results[[1]]
    if (!identical(result$status, "accepted")) {
      problems <- vapply(result$errors, function(e) paste0(paste(unlist(e$location), collapse = "/"), ": ", e$message), "")
      cli::cli_abort(
        c(
          "The index refused {.val {name}}.", set_names(utils::head(problems, 5), rep("x", min(length(problems), 5))),
          i = if (i > 1) "The {i - 1} document{?s} before it {?is/are} in the index."
        ),
        class = c("gagnant_error_refused", "gagnant_error")
      )
    }
    added[[i]] <- result
  }
  invisible(tibble(
    document = names(documents),
    document_id = field(added, "document_id"),
    passages = field(added, "chunk_count", integer())
  ))
}

index_value <- function(x) {
  if (is.factor(x)) x <- as.character(x)
  if (inherits(x, "Date")) x <- as.POSIXct(x)
  if (inherits(x, "POSIXt")) x <- format(x, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
  # an optional field without a value
  if (length(x) == 1 && is.na(x)) NULL else x
}

# A named list, with the pages of each document: a tibble with `page` and `text`.
as_index_documents <- function(documents, error_call = caller_env()) {
  if (inherits(documents, "gagnant_ocr")) documents <- list(documents)
  is_ocr <- is_bare_list(documents) && all(vapply(documents, inherits, NA, "gagnant_ocr"))
  if (length(documents) == 0 || !(is_ocr || is.character(documents) && !anyNA(documents))) {
    cli::cli_abort("{.arg documents} must be results of {.fn ocr}, or texts, not {.obj_type_friendly {documents}}.", call = error_call)
  }
  names <- names(documents) %||% rep("", length(documents))
  if (is_ocr) {
    sources <- vapply(documents, function(x) attr(x, "source") %||% "", "")
    names[!nzchar(names)] <- sources[!nzchar(names)]
    pages <- lapply(documents, function(x) {
      all <- ocr_pages(x)
      tibble(page = all$page, text = all$markdown)
    })
  } else {
    pages <- lapply(unname(documents), function(x) tibble(page = NA_integer_, text = x))
  }
  if (!all(nzchar(names)) || anyDuplicated(names)) {
    cli::cli_abort("Each document must have its own name.", call = error_call)
  }
  set_names(pages, names)
}

# Passages of at most `size` characters. They end with a paragraph, or else a line, a
# sentence or a word. Positions are in the text of all the pages.
cut_passages <- function(pages, size) {
  out <- list()
  offset <- 0L
  for (i in seq_len(nrow(pages))) {
    text <- pages$text[[i]]
    total <- nchar(text)
    from <- 1L
    while (from <= total) {
      to <- min(from + size - 1L, total)
      if (to < total) to <- from + cut_at(substr(text, from, to)) - 1L
      piece <- substr(text, from, to)
      if (grepl("\\S", piece)) {
        out[[length(out) + 1]] <- tibble(page = pages$page[[i]], text = piece, start = offset + from - 1L, end = offset + to)
      }
      from <- to + 1L
    }
    offset <- offset + total + 2L
  }
  if (length(out)) do.call(rbind, out) else tibble(page = integer(), text = character(), start = integer(), end = integer())
}

# Where to cut, but not in the first half, which would make small passages.
cut_at <- function(text) {
  for (mark in c("\n\n", "\n", "[.!?]\\s", "\\s")) {
    found <- gregexpr(mark, text)[[1]]
    ends <- found + attr(found, "match.length") - 1L
    ends <- ends[found > 0 & ends > nchar(text) / 2]
    if (length(ends)) return(max(ends))
  }
  nchar(text)
}

#' @rdname search_index
#' @export
index_search <- function(index, query, ..., n = 10, method = c("both", "meaning", "words"), filter = NULL) {
  check_dots_empty()
  method <- arg_match(method)
  check_string(query)
  if (!is_scalar_integerish(n, finite = TRUE) || n < 1 || n > 100) {
    cli::cli_abort("{.arg n} must be a whole number, from 1 to 100.")
  }
  n <- as.integer(n)
  # the API takes at most 20 words
  words <- list(type = "keyword", query = paste(utils::head(strsplit(trimws(query), "[[:space:][:punct:]]+")[[1]], 20), collapse = " "), top_k = n)
  meaning <- list(type = "nearest_neighbour", query = query, top_k = n)
  retriever <- switch(
    method,
    both = list(type = "rrf", retrievers = list(words, meaning), top_k = n),
    meaning = meaning,
    words = words
  )
  retriever$filter <- index_filter(filter)
  resp <- call_api("POST", index_path(index_name(index), "search"), body = list(retriever = retriever))
  hits <- httr2::resp_body_json(resp)$hits
  chunks <- lapply(hits, `[[`, "chunk")
  tibble(
    document = field(chunks, "source_id"),
    page = field(chunks, "page", integer()),
    text = field(chunks, "content"),
    score = field(hits, "score", double()),
    document_id = field(chunks, "document_id"),
    passage = hits %||% list()
  )
}

index_filter <- function(filter, error_call = caller_env()) {
  if (is.null(filter)) {
    return(NULL)
  }
  if (!is_bare_list(filter) || length(filter) == 0 || !is_named(filter)) {
    cli::cli_abort("{.arg filter} must be a named list.", call = error_call)
  }
  # a filter of the API
  if (is_string(filter$type) && filter$type %in% c("equal", "in", "contains", "range", "and", "or", "not")) {
    return(filter)
  }
  matches <- unname(Map(function(field, values) {
    if (!is.atomic(values) || length(values) == 0 || anyNA(values)) {
      cli::cli_abort("The filter {.field {field}} must have values.", call = error_call)
    }
    if (length(values) == 1) {
      list(type = "equal", field = field, value = values)
    } else {
      list(type = "in", field = field, values = as.list(values))
    }
  }, names(filter), filter))
  if (length(matches) == 1) matches[[1]] else list(type = "and", matches = matches)
}

#' @rdname search_index
#' @export
index_remove <- function(index, document_id) {
  name <- index_name(index)
  if (!is.character(document_id) || length(document_id) == 0 || anyNA(document_id)) {
    cli::cli_abort("{.arg document_id} must be a character vector, not {.obj_type_friendly {document_id}}.")
  }
  ids <- unique(document_id)
  missing <- character()
  for (some in split(ids, ceiling(seq_along(ids) / 100))) {
    resp <- call_api("DELETE", index_path(name, "documents"), body = list(document_ids = as.list(some)))
    missing <- c(missing, unlist(httr2::resp_body_json(resp)$missing))
  }
  if (length(missing)) cli::cli_warn("These documents were not in the index: {.val {missing}}.")
  invisible(NULL)
}

#' @rdname search_index
#' @export
index_delete <- function(index) {
  call_api("DELETE", index_path(index_name(index)))
  invisible(NULL)
}
