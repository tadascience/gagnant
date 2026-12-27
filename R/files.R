#' Files stored by Mistral
#'
#' @description
#' Upload files to Mistral, and manage them. [ocr()] uploads and deletes files
#' by itself, so these functions are only needed to keep files or to use them
#' several times.
#'
#' * `file_upload()` uploads a file.
#' * `file_list()` lists the files that your organisation has uploaded.
#' * `file_get()` retrieves the description of a file.
#' * `file_download()` downloads its content.
#' * `file_url()` creates a temporary URL. Anyone who has it can read the file.
#' * `file_delete()` deletes the file.
#'
#' Files stay on Mistral's servers until they are deleted or expire.
#'
#' @param path For `file_upload()`, the file to upload, of at most 512 MB. For
#'   `file_download()`, where to save the content.
#' @param purpose What the file is for: `"ocr"`, `"batch"`, `"fine-tune"` or
#'   `"agentic_safety"`.
#' @param visibility Who can see the file: everyone in the `"workspace"`, or
#'   only the `"user"`.
#' @param file A file, from `file_upload()`, `file_get()` or the `file` column
#'   of `file_list()`. The identifier of a file also works.
#' @param search,source,sample_type,mimetypes Only list the files that match.
#'   All but `search` accept several values.
#' @param max Maximum number of files to list.
#' @param overwrite Replace `path` if it exists?
#' @param expiry A number of hours. For `file_upload()`, when Mistral deletes the file,
#'   from 1 to 336: by default, it is kept. For `file_url()`, when the URL stops
#'   working, from 1 to 168.
#'
#' @return
#' * `file_upload()` and `file_get()`: a `gagnant_file` object, a list with the
#'   fields that the API returned.
#' * `file_list()`: a tibble with one row per file. The `file` column holds the
#'   `gagnant_file` objects.
#' * `file_download()`: `path`, invisibly.
#' * `file_url()`: a string.
#' * `file_delete()`: `NULL`, invisibly.
#'
#' @name files
#' @examples
#' \dontrun{
#' file <- file_upload("report.pdf")
#' ocr(file)
#' file_url(file, expiry = 1)
#' file_delete(file)
#'
#' # delete the files uploaded for OCR
#' uploaded <- file_list(purpose = "ocr")
#' for (file in uploaded$file) file_delete(file)
#' }
NULL

#' @rdname files
#' @export
file_upload <- function(path, purpose = "ocr", visibility = c("workspace", "user"), expiry = NULL) {
  visibility <- arg_match(visibility)
  if (!is.null(expiry) && (!is_scalar_integerish(expiry, finite = TRUE) || expiry < 1 || expiry > 336)) {
    cli::cli_abort("{.arg expiry} must be a whole number of hours, from 1 to 336.")
  }
  resp_file(perform(req_file_upload(path, purpose, visibility, expiry)))
}

req_file_upload <- function(path, purpose = "ocr", visibility = "workspace", expiry = NULL, error_call = caller_env()) {
  check_file_exists(path, error_call = error_call)
  check_string(purpose, error_call = error_call)

  req <- req_gagnant("v1", "files", repeatable = FALSE, error_call = error_call)
  httr2::req_body_multipart(
    req,
    purpose = purpose,
    visibility = visibility,
    expiry = if (!is.null(expiry)) format(expiry, scientific = FALSE),
    file = curl::form_file(path)
  )
}

resp_file <- function(resp) {
  new_file(httr2::resp_body_json(resp))
}

new_file <- function(x) {
  structure(x, class = "gagnant_file")
}

#' @rdname files
#' @export
file_list <- function(purpose = NULL, search = NULL, source = NULL, sample_type = NULL, mimetypes = NULL, max = Inf) {
  check_max(max)
  page_size <- min(100, ceiling(max))
  files <- list()
  page <- 0

  repeat {
    req <- req_file_list(
      page = page, page_size = page_size, purpose = purpose, search = search,
      source = source, sample_type = sample_type, mimetypes = mimetypes
    )
    body <- httr2::resp_body_json(perform(req))
    files <- c(files, body$data)
    page <- page + 1

    done <- if (is.null(body$total)) {
      length(body$data) < page_size
    } else {
      length(files) >= body$total
    }
    if (done || length(body$data) == 0 || length(files) >= max) break
  }

  tibble_files(utils::head(files, max))
}

req_file_list <- function(page = 0, page_size = 100, purpose = NULL, search = NULL, source = NULL,
                          sample_type = NULL, mimetypes = NULL, error_call = caller_env()) {
  req_query(
    req_gagnant("v1", "files", error_call = error_call),
    page = page,
    page_size = page_size,
    purpose = purpose,
    search = search,
    source = source,
    sample_type = sample_type,
    mimetypes = mimetypes
  )
}

tibble_files <- function(files) {
  tibble(
    id = field(files, "id"),
    filename = field(files, "filename"),
    purpose = field(files, "purpose"),
    bytes = field(files, "bytes", double()),
    mimetype = field(files, "mimetype"),
    created_at = as_time(field(files, "created_at", double())),
    expires_at = as_time(field(files, "expires_at", double())),
    file = lapply(files, new_file)
  )
}

#' @rdname files
#' @export
file_get <- function(file) {
  resp_file(perform(req_file(file)))
}

req_file <- function(file, ..., error_call = caller_env()) {
  req_gagnant("v1", "files", file_id(file, error_call = error_call), ..., error_call = error_call)
}

#' @rdname files
#' @export
file_download <- function(file, path, overwrite = FALSE) {
  check_string(path)
  check_can_write(path, overwrite)
  resp <- perform(req_file(file, "content"))
  writeBin(httr2::resp_body_raw(resp), path)
  invisible(path)
}

#' @rdname files
#' @export
file_url <- function(file, expiry = 24) {
  req <- req_query(req_file(file, "url"), expiry = expiry)
  httr2::resp_body_json(perform(req))$url
}

#' @rdname files
#' @export
file_delete <- function(file) {
  perform(req_file_delete(file))
  invisible(NULL)
}

req_file_delete <- function(file, error_call = caller_env()) {
  httr2::req_method(req_file(file, error_call = error_call), "DELETE")
}

file_id <- function(file, error_call = caller_env()) {
  if (inherits(file, "gagnant_file")) {
    return(file$id)
  }
  if (!is_string(file) || is.na(file) || !nzchar(file)) {
    cli::cli_abort(
      "{.arg file} must be a file from {.fn file_upload}, or its identifier, not {.obj_type_friendly {file}}.",
      call = error_call
    )
  }
  file
}

#' @export
print.gagnant_file <- function(x, ...) {
  cat("<gagnant_file> ", x$filename %||% "unnamed", "\n", sep = "")
  cat("id:      ", x$id, "\n", sep = "")
  if (!is.null(x$purpose)) cat("purpose: ", x$purpose, "\n", sep = "")
  if (!is.null(x$bytes)) cat("size:    ", plural(x$bytes, "byte"), "\n", sep = "")
  invisible(x)
}
