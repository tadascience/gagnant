#' Extract the text of a document
#'
#' `ocr()` sends a document to Mistral, and returns its content as markdown,
#' page by page.
#'
#' @section Where the document goes:
#' A local file is uploaded to Mistral, processed, then deleted from their
#' servers, even when processing fails. When the deletion fails, a warning gives
#' the identifier of the file, for [file_delete()]. With `keep = TRUE` the
#' file is not deleted, and its identifier is reported.
#'
#' Meanwhile, only you can see the file. If R stops before the file is deleted,
#' Mistral deletes it after an hour.
#'
#' With the `MISTRAL_REGION` environment variable, nothing is uploaded: the
#' document is in the request. See [regions].
#'
#' A file that you uploaded yourself with [file_upload()] is never deleted.
#'
#' @section Documents:
#' PDF, images, Office documents and text files, among others, of at most 50 MB
#' and 1,000 pages. EPUB, DOC and EML files cannot be uploaded: give their URL.
#' A URL is treated as an image when its path ends with the extension of one.
#'
#' @param document The path of a file, a URL starting with `http://` or
#'   `https://`, or a file from [file_upload()]. A string is never treated as
#'   the identifier of a file: use [file_get()] for that.
#' @param ... These dots are for future extensions and must be empty.
#' @param model The OCR model.
#' @param pages The pages to process, as numbers starting from 1. All of them by
#'   default. The API counts from 0: `ocr()` converts.
#' @param keep Keep the uploaded file on Mistral's servers? Only used when
#'   `document` is a path.
#' @param include_image_base64 Return the figures found in the document? Needed
#'   by [ocr_save_images()].
#' @param image_limit,image_min_size Maximum number of figures to extract, and
#'   their minimum width and height.
#' @param table_format Extract tables separately, as `"markdown"` or `"html"`.
#'   By default they are part of the text.
#' @param extract_header,extract_footer Extract the header and footer of the
#'   pages separately, and remove them from the text?
#' @param include_blocks Return the position of each block of content?
#' @param confidence_scores_granularity Return confidence scores for each
#'   `"page"`, `"block"` or `"word"`.
#' @param document_annotation_format,bbox_annotation_format,document_annotation_prompt
#'   Extract structured data from the document, or from each figure. The formats
#'   are lists, sent as they are:
#'   `list(type = "json_schema", json_schema = list(name = , schema = ))`.
#'
#' @return A `gagnant_ocr` object: a list with the fields that the API returned.
#'   Use [ocr_markdown()] and [ocr_pages()] to work with it. In the list itself,
#'   the `index` of a page counts from 0.
#' @seealso [ocr_markdown()] to use the result in a chat.
#' @export
#' @examples
#' \dontrun{
#' doc <- ocr("report.pdf")
#' doc
#' ocr_pages(doc)
#'
#' # only the first two pages, with their figures
#' ocr("report.pdf", pages = 1:2, include_image_base64 = TRUE)
#'
#' # upload once, use several times
#' file <- file_upload("report.pdf")
#' ocr(file, pages = 1)
#' ocr(file, pages = 2)
#' file_delete(file)
#' }
ocr <- function(document,
                ...,
                model = "mistral-ocr-latest",
                pages = NULL,
                keep = FALSE,
                include_image_base64 = FALSE,
                image_limit = NULL,
                image_min_size = NULL,
                table_format = NULL,
                extract_header = FALSE,
                extract_footer = FALSE,
                include_blocks = TRUE,
                confidence_scores_granularity = NULL,
                document_annotation_format = NULL,
                document_annotation_prompt = NULL,
                bbox_annotation_format = NULL) {
  check_dots_empty()
  check_bool(keep)
  is_file <- inherits(document, "gagnant_file")
  if (!is_file) check_string(document)

  # Build everything that can fail before uploading.
  options <- list(
    model = model,
    pages = pages,
    include_image_base64 = include_image_base64,
    image_limit = image_limit,
    image_min_size = image_min_size,
    table_format = table_format,
    extract_header = extract_header,
    extract_footer = extract_footer,
    include_blocks = include_blocks,
    confidence_scores_granularity = confidence_scores_granularity,
    document_annotation_format = document_annotation_format,
    document_annotation_prompt = document_annotation_prompt,
    bbox_annotation_format = bbox_annotation_format
  )
  options <- ocr_options(options)

  if (is_file) {
    source <- document$filename %||% document$id
    chunk <- ocr_file_chunk(document)
  } else if (is_url(document)) {
    source <- url_name(document)
    chunk <- ocr_url_chunk(document)
  } else if (!is.null(api_region())) {
    # the regional addresses do not keep files: the document is in the request
    if (keep) cli::cli_abort("{.code keep = TRUE} is not possible with {.envvar MISTRAL_REGION}: see {.topic gagnant::regions}.")
    source <- basename(document)
    chunk <- ocr_data_chunk(document)
  } else {
    source <- basename(document)
    file <- resp_file(perform(if (keep) {
      req_file_upload(document, purpose = "ocr")
    } else {
      # it also expires, in case R stops before it is deleted
      req_file_upload(document, purpose = "ocr", visibility = "user", expiry = 1)
    }))
    if (keep) {
      cli::cli_inform(c(i = "Keeping {.val {source}} on Mistral's servers, as file {.val {file$id}}."))
    } else {
      on.exit(delete_uploaded(file), add = TRUE)
    }
    chunk <- ocr_file_chunk(file)
  }

  resp_ocr(perform(req_ocr(chunk, options)), source = source)
}

req_ocr <- function(chunk, options, error_call = caller_env()) {
  req <- req_gagnant("v1", "ocr", error_call = error_call)
  httr2::req_body_json(req, c(list(document = chunk), options))
}

resp_ocr <- function(resp, source = NULL) {
  structure(httr2::resp_body_json(resp), source = source, class = "gagnant_ocr")
}

ocr_options <- function(options, error_call = caller_env()) {
  check_string(options$model, arg = "model", error_call = error_call)
  for (arg in c("include_image_base64", "extract_header", "extract_footer", "include_blocks")) {
    check_bool(options[[arg]], arg = arg, error_call = error_call)
  }
  check_choice(options$table_format, c("markdown", "html"), "table_format", error_call)
  check_choice(
    options$confidence_scores_granularity, c("page", "block", "word"),
    "confidence_scores_granularity", error_call
  )

  pages <- options$pages
  if (!is.null(pages)) {
    if (!is_integerish(pages, finite = TRUE) || length(pages) == 0 || any(pages < 1)) {
      cli::cli_abort("{.arg pages} must be page numbers, starting from 1.", call = error_call)
    }
    # as.list(), so that a single page is still sent as an array
    options$pages <- as.list(as.integer(pages) - 1L)
  }
  compact(options)
}

check_bool <- function(x, arg = caller_arg(x), error_call = caller_env()) {
  if (!is_bool(x)) {
    cli::cli_abort("{.arg {arg}} must be `TRUE` or `FALSE`.", call = error_call)
  }
}

check_choice <- function(x, choices, arg, error_call) {
  if (!is.null(x) && !(is_string(x) && x %in% choices)) {
    cli::cli_abort("{.arg {arg}} must be one of {.or {.val {choices}}}.", call = error_call)
  }
}

is_url <- function(x) {
  grepl("^https?://", x, ignore.case = TRUE)
}

# The query of a URL may hold a signature: leave it out of what is displayed.
url_name <- function(url) {
  sub("[?#].*$", "", url)
}

ocr_file_chunk <- function(file) {
  list(type = "file", file_id = file$id)
}

ocr_url_chunk <- function(url) {
  image <- "[.](jpe?g|png|avif|tiff?|gif|hei[fc]|bmp|webp)$"
  if (grepl(image, url_name(url), ignore.case = TRUE)) {
    list(type = "image_url", image_url = url)
  } else {
    list(type = "document_url", document_url = url)
  }
}

# The content of a file, in the request.
ocr_data_chunk <- function(path, error_call = caller_env()) {
  check_file_exists(path, error_call = error_call)
  type <- mime_type(path)
  url <- paste0("data:", type, ";base64,", base64_file(path))
  if (startsWith(type, "image/")) {
    list(type = "image_url", image_url = url)
  } else {
    list(type = "document_url", document_url = url, document_name = basename(path))
  }
}

delete_uploaded <- function(file) {
  tryCatch(
    file_delete(file),
    error = function(cnd) {
      cli::cli_warn(
        c(
          "Could not delete the uploaded file from Mistral's servers.",
          x = "{conditionMessage(cnd)}",
          i = "Try again with {.code file_delete(\"{file$id}\")}."
        ),
        class = "gagnant_warning_file_not_deleted",
        file_id = file$id
      )
    }
  )
}
