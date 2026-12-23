#' Libraries of documents, searched by Mistral
#'
#' @description
#' **Experimental**: Mistral presents this part of its API as beta. Libraries are
#' searched during a [conversation][conversation_start()], a part of the API that
#' Mistral is about to deprecate. For code that has to last, use [tool_ocr()] or
#' give the result of [ocr()] to [chat_complete()].
#'
#' A library is a set of documents that Mistral stores and searches. Give it to
#' [conversation_start()] for the model to answer from the documents.
#'
#' * `library_create()` creates a library, and `library_delete()` deletes it with
#'   all its documents.
#' * `library_upload()` adds documents: files, or all those of a folder.
#' * `library_wait()` waits until the documents are processed. **A document cannot
#'   be searched before that.**
#' * `library_documents()` lists the documents.
#' * `library_text()` gives the text that Mistral extracted from a document.
#' * `library_remove()` deletes one document.
#' * `library_list()` lists the libraries, and `library_get()` retrieves one.
#'
#' @section Who can see a library:
#' According to the reference of the API, a library created with an API key is
#' **shared with the whole workspace** by default. With `owner = "user"`, it is
#' private. Only some keys can create private libraries.
#'
#' Documents stay on Mistral's servers until they are deleted.
#'
#' @section Searches:
#' During a conversation, the model searches the library when it finds it useful.
#' This happens at Mistral, without asking first. It only has access to the
#' libraries that you give.
#'
#' @section Uploading a folder:
#' `library_upload()` takes the documents of a folder and of its subfolders: PDF,
#' Office and OpenDocument files, images, and text files with the extension `txt`,
#' `md` or `csv`. It leaves out the other files, hidden files, and symbolic links
#' that lead outside of the folder. A file given by its own path is always
#' uploaded.
#'
#' @param name A name for the library.
#' @param description What the library is about.
#' @param owner Who owns the library: the `"workspace"`, or only the `"user"`. By
#'   default, Mistral decides.
#' @param chunk_size Size of the pieces that documents are split into for the
#'   search: a number of characters, from 256 to 32768. By default, Mistral
#'   decides.
#' @param library A library, from `library_create()`, `library_get()` or the
#'   `library` column of `library_list()`. The identifier of a library also works.
#' @param path Paths of files and folders to upload.
#' @param document A document, from the `document` column of `library_documents()`
#'   or `library_upload()`.
#' @param timeout Maximum time to wait, in seconds. It is an error if some
#'   documents are not processed by then. They continue to be processed.
#' @param interval Time between two checks, in seconds.
#' @param search Only list what has this text in its name.
#' @param max Maximum number of libraries or documents to list.
#'
#' @return
#' * `library_create()` and `library_get()`: a `gagnant_library` object, a list
#'   with the fields that the API returned.
#' * `library_upload()`, `library_documents()` and `library_wait()`: a tibble with
#'   one row per document, and the columns `id`, `name`, `status`, `pages`,
#'   `size`, `summary`, `created_at` and `document`, which holds the objects.
#'   `library_wait()` returns it invisibly, with a warning if some documents could
#'   not be processed.
#' * `library_list()`: a tibble with one row per library. The `library` column
#'   holds the objects.
#' * `library_text()`: a string.
#' * `library_delete()` and `library_remove()`: `NULL`, invisibly.
#'
#' @name libraries
#' @examplesIf FALSE
#' lib <- library_create("Annual reports")
#' library_upload(lib, "reports")
#' library_wait(lib)
#'
#' conv <- conversation_start("Compare revenue across years", library = lib)
#' chat_text(conv)
#' chat_sources(conv)
#'
#' docs <- library_documents(lib)
#' library_text(docs$document[[1]])
#'
#' library_delete(lib)
NULL

#' @rdname libraries
#' @export
library_create <- function(name, description = NULL, owner = NULL, chunk_size = NULL) {
  check_string(name)
  if (!is.null(description)) check_string(description)
  if (!is.null(owner)) {
    owner <- switch(arg_match(owner, c("workspace", "user")), workspace = "Workspace", user = "User")
  }
  if (!is.null(chunk_size) && !(is_scalar_integerish(chunk_size, finite = TRUE) && chunk_size >= 256 && chunk_size <= 32768)) {
    cli::cli_abort("{.arg chunk_size} must be a whole number, from 256 to 32768.")
  }
  body <- compact(list(name = name, description = description, owner_type = owner, chunk_size = chunk_size))
  req <- req_gagnant("v1", "libraries", repeatable = FALSE)
  resp_library(perform(httr2::req_body_json(req, body)))
}

resp_library <- function(resp) {
  new_library(httr2::resp_body_json(resp))
}

new_library <- function(x) {
  structure(x, class = "gagnant_library")
}

req_library <- function(library, ..., repeatable = TRUE, error_call = caller_env()) {
  id <- library_id(library, error_call = error_call)
  req_gagnant("v1", "libraries", id, ..., repeatable = repeatable, error_call = error_call)
}

library_id <- function(library, error_call = caller_env()) {
  if (inherits(library, "gagnant_library")) {
    library <- library[["id"]]
  }
  if (!is_string(library) || is.na(library) || !nzchar(library)) {
    cli::cli_abort(
      "{.arg library} must be a library from {.fn library_create}, or its identifier, not {.obj_type_friendly {library}}.",
      call = error_call
    )
  }
  library
}

#' @rdname libraries
#' @export
library_list <- function(search = NULL, max = Inf) {
  check_max(max)
  if (!is.null(search)) check_string(search)
  libraries <- list()
  token <- NULL

  repeat {
    req <- httr2::req_url_query(
      req_gagnant("v1", "libraries"),
      page_size = min(100, ceiling(max)), page_token = token, search = search
    )
    body <- httr2::resp_body_json(perform(req))
    libraries <- c(libraries, body$data)
    token <- body$next_page_token
    if (is.null(token) || length(body$data) == 0 || length(libraries) >= max) break
  }

  libraries <- utils::head(libraries, max)
  tibble(
    id = field(libraries, "id"),
    name = field(libraries, "name"),
    documents = field(libraries, "nb_documents", integer()),
    size = field(libraries, "total_size", double()),
    owner_type = field(libraries, "owner_type"),
    created_at = as_iso_time(field(libraries, "created_at")),
    library = lapply(libraries, new_library)
  )
}

#' @rdname libraries
#' @export
library_get <- function(library) {
  resp_library(perform(req_library(library)))
}

#' @rdname libraries
#' @export
library_delete <- function(library) {
  perform(httr2::req_method(req_library(library), "DELETE"))
  invisible(NULL)
}

# Documents --------------------------------------------------------------------

#' @rdname libraries
#' @export
library_upload <- function(library, path) {
  library_id(library)
  files <- files_to_upload(path)
  documents <- list()

  for (file in files) {
    document <- tryCatch(
      resp_library_document(perform(req_library_upload(library, file))),
      gagnant_error = function(cnd) {
        if (length(files) == 1) cnd_signal(cnd)
        cli::cli_abort(
          c(
            "Could not upload {.path {file}}.",
            i = "{length(documents)} of {length(files)} documents were uploaded before: see {.fn library_documents}."
          ),
          class = setdiff(class(cnd), c("rlang_error", "error", "condition")),
          parent = cnd,
          call = quote(library_upload())
        )
      }
    )
    documents <- c(documents, list(document))
  }
  tibble_documents(documents)
}

# All the paths are checked before anything is uploaded.
files_to_upload <- function(path, error_call = caller_env()) {
  if (!is_character(path) || length(path) == 0 || anyNA(path)) {
    cli::cli_abort("{.arg path} must be paths of files or folders.", call = error_call)
  }
  missing <- path[!file.exists(path)]
  if (length(missing)) {
    cli::cli_abort("{.arg path} must exist: cannot find {.path {missing}}.", call = error_call)
  }
  files <- lapply(path, function(p) if (dir.exists(p)) unname(list_documents(real_path(p))) else real_path(p))
  empty <- path[lengths(files) == 0]
  if (length(empty)) {
    cli::cli_abort("There are no documents in {.path {empty}}.", call = error_call)
  }
  unique(unlist(files))
}

req_library_upload <- function(library, file, error_call = caller_env()) {
  req <- req_library(library, "documents", repeatable = FALSE, error_call = error_call)
  httr2::req_body_multipart(req, file = curl::form_file(file))
}

resp_library_document <- function(resp) {
  new_library_document(httr2::resp_body_json(resp))
}

new_library_document <- function(x) {
  structure(x, class = "gagnant_library_document")
}

tibble_documents <- function(documents) {
  tibble(
    id = field(documents, "id"),
    name = field(documents, "name"),
    status = field(documents, "process_status"),
    pages = field(documents, "number_of_pages", integer()),
    size = field(documents, "size", double()),
    summary = field(documents, "summary"),
    created_at = as_iso_time(field(documents, "created_at")),
    document = lapply(documents, new_library_document)
  )
}

#' @rdname libraries
#' @export
library_documents <- function(library, search = NULL, max = Inf) {
  check_max(max)
  if (!is.null(search)) check_string(search)
  page_size <- min(100, ceiling(max))
  documents <- list()
  page <- 0

  repeat {
    req <- httr2::req_url_query(
      req_library(library, "documents"),
      page = page, page_size = page_size, search = search
    )
    body <- httr2::resp_body_json(perform(req))
    documents <- c(documents, body$data)
    page <- page + 1
    more <- body$pagination$has_more %||% (length(body$data) == page_size)
    if (!more || length(body$data) == 0 || length(documents) >= max) break
  }
  tibble_documents(utils::head(documents, max))
}

#' @rdname libraries
#' @export
library_wait <- function(library, timeout = 600, interval = 2) {
  check_seconds(timeout)
  check_seconds(interval)
  start <- Sys.time()
  bar <- NULL

  repeat {
    documents <- library_documents(library)
    waiting <- documents$status %in% c("todo", "in_progress", "waiting_for_capacity")
    if (!any(waiting)) break

    if (as.numeric(Sys.time() - start, units = "secs") >= timeout) {
      cli::cli_abort(
        c(
          "{sum(waiting)} of {nrow(documents)} documents {?is/are} not processed after {timeout} second{?s}.",
          i = "Call {.fn library_wait} again to wait longer."
        ),
        class = c("gagnant_error_timeout", "gagnant_error")
      )
    }
    if (is.null(bar)) bar <- cli::cli_progress_bar("Processing documents", total = nrow(documents))
    cli::cli_progress_update(set = sum(!waiting), total = nrow(documents), id = bar)
    Sys.sleep(interval)
  }

  failed <- documents$name[documents$status %in% c("error", "missing_content")]
  if (length(failed)) {
    cli::cli_warn(
      "Mistral could not process {.file {failed}}: {?it/they} cannot be searched.",
      class = "gagnant_warning_not_processed"
    )
  }
  invisible(documents)
}

check_seconds <- function(x, arg = caller_arg(x), error_call = caller_env()) {
  if (!is.numeric(x) || length(x) != 1 || is.na(x) || x < 0) {
    cli::cli_abort("{.arg {arg}} must be a number of seconds.", call = error_call)
  }
}

#' @rdname libraries
#' @export
library_text <- function(document) {
  resp <- perform(req_library_document(document, "text_content"))
  httr2::resp_body_json(resp)$text
}

#' @rdname libraries
#' @export
library_remove <- function(document) {
  perform(httr2::req_method(req_library_document(document), "DELETE"))
  invisible(NULL)
}

# A document knows its library. An identifier alone would not be enough.
req_library_document <- function(document, ..., error_call = caller_env()) {
  if (!inherits(document, "gagnant_library_document")) {
    cli::cli_abort(
      "{.arg document} must come from the {.field document} column of {.fn library_documents}, not {.obj_type_friendly {document}}.",
      call = error_call
    )
  }
  req_library(document$library_id, "documents", document$id, ..., error_call = error_call)
}

# In a conversation, libraries are a tool that runs at Mistral.
library_tool <- function(library, error_call = caller_env()) {
  if (is.null(library)) {
    return(NULL)
  }
  if (!is_bare_list(library)) library <- list(library)
  if (length(library) == 0) {
    cli::cli_abort("{.arg library} must have at least one library.", call = error_call)
  }
  ids <- lapply(unname(library), library_id, error_call = error_call)
  list(list(type = "document_library", library_ids = ids))
}

#' @export
print.gagnant_library <- function(x, ...) {
  cat("<gagnant_library> ", x$name, "\n", sep = "")
  cat("id:        ", x$id, "\n", sep = "")
  if (!is.null(x$nb_documents)) cat("documents: ", x$nb_documents, "\n", sep = "")
  if (!is.null(x$owner_type)) cat("owner:     ", x$owner_type, "\n", sep = "")
  invisible(x)
}

#' @export
print.gagnant_library_document <- function(x, ...) {
  cat("<gagnant_library_document> ", x$name, "\n", sep = "")
  cat("id:     ", x$id, "\n", sep = "")
  if (!is.null(x$process_status)) cat("status: ", x$process_status, "\n", sep = "")
  if (!is.null(x$number_of_pages)) cat("pages:  ", x$number_of_pages, "\n", sep = "")
  invisible(x)
}
