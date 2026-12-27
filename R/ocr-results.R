#' Work with the result of OCR
#'
#' @description
#' * `ocr_markdown()` gives the whole document as one string.
#' * `ocr_pages()` gives a tibble with one row per page.
#' * `ocr_save_images()` saves the figures to files.
#'
#' Tables that were extracted separately, with the `table_format` argument of
#' [ocr()], are put back where they were in the text.
#'
#' @section Using a document in a chat:
#' `ocr_markdown(page_markers = TRUE)` gives text to send to a model, with
#' gagnant or with another package such as
#' [ellmer](https://ellmer.tidyverse.org). Each page is between
#' `<page number="3">` and `</page>`, so that the model can say which page its
#' answer comes from.
#'
#' Chats usually send their whole history with each message, so a long document
#' counts in the tokens of every turn. To limit this, only process the `pages`
#' you need, or start a new chat for unrelated questions.
#'
#' @param x A result of [ocr()].
#' @param page_markers Mark where each page starts and ends?
#' @param dir Directory where to save the figures. It is created if needed.
#' @param overwrite Replace files that exist?
#'
#' @return
#' * `ocr_markdown()`: a string.
#' * `ocr_pages()`: a tibble with the columns `page`, counted from 1,
#'   `markdown`, `header`, `footer`, `width`, `height`, `dpi`, and the
#'   list-columns `images`, `tables` and `hyperlinks`.
#' * `ocr_save_images()`: a tibble with the columns `page`, `id` and `path`,
#'   invisibly.
#'
#' @name ocr_results
#' @examples
#' \dontrun{
#' doc <- ocr("report.pdf", include_image_base64 = TRUE)
#' writeLines(ocr_markdown(doc), "report.md")
#' ocr_pages(doc)
#' # the markdown refers to figures by name, so save them next to it
#' ocr_save_images(doc, ".")
#'
#' # text to send to a model, for example with the chat() method of an ellmer chat
#' text <- ocr_markdown(doc, page_markers = TRUE)
#' }
NULL

#' @rdname ocr_results
#' @export
ocr_markdown <- function(x, page_markers = FALSE) {
  check_ocr(x)
  check_bool(page_markers)
  pages <- ocr_pages(x)
  text <- pages$markdown
  if (page_markers) {
    text <- sprintf("<page number=\"%d\">\n%s\n</page>", pages$page, text)
  }
  paste(text, collapse = "\n\n")
}

#' @rdname ocr_results
#' @export
ocr_pages <- function(x) {
  check_ocr(x)
  pages <- x$pages
  dimensions <- lapply(pages, `[[`, "dimensions")
  tibble(
    page = page_number(pages),
    markdown = vapply(pages, page_markdown, ""),
    header = field(pages, "header"),
    footer = field(pages, "footer"),
    width = field(dimensions, "width", integer()),
    height = field(dimensions, "height", integer()),
    dpi = field(dimensions, "dpi", integer()),
    images = lapply(pages, function(page) page$images %||% list()),
    tables = lapply(pages, function(page) page$tables %||% list()),
    hyperlinks = lapply(pages, function(page) as.character(unlist(page$hyperlinks)))
  )
}

#' @rdname ocr_results
#' @export
ocr_save_images <- function(x, dir, overwrite = FALSE) {
  check_ocr(x)
  check_string(dir)
  images <- ocr_figures(x)
  # The names come from the API: never let them leave `dir`.
  images$path <- file.path(dir, basename(images$id))
  if (anyDuplicated(images$path)) {
    cli::cli_abort("Several figures have the same name: {.val {unique(images$id[duplicated(images$path)])}}.")
  }
  check_can_write(images$path, overwrite)

  dir.create(dir, showWarnings = FALSE, recursive = TRUE)
  for (i in seq_len(nrow(images))) {
    writeBin(jsonlite::base64_dec(images$data[[i]]), images$path[[i]])
  }
  invisible(images[c("page", "id", "path")])
}

# One row per figure that has data, which is base64 without its data URI prefix.
ocr_figures <- function(x, error_call = caller_env()) {
  images <- lapply(x$pages, function(page) page$images %||% list())
  page <- rep(page_number(x$pages), lengths(images))
  images <- unlist(images, recursive = FALSE) %||% list()
  uri <- field(images, "image_base64")

  if (length(images) && all(is.na(uri))) {
    cli::cli_abort(
      c(
        "The figures of this document were not requested.",
        i = "Use {.code ocr(include_image_base64 = TRUE)}."
      ),
      class = c("gagnant_error_no_images", "gagnant_error"),
      call = error_call
    )
  }

  prefix <- "^data:([^;,]+);base64,"
  type <- ifelse(grepl(prefix, uri), sub(paste0(prefix, ".*"), "\\1", uri), "image/jpeg")
  figures <- tibble(
    page = page,
    id = field(images, "id"),
    type = as.character(type),
    data = sub(prefix, "", uri)
  )
  figures[!is.na(uri), ]
}

page_number <- function(pages) {
  field(pages, "index", integer()) + 1L
}

page_markdown <- function(page) {
  markdown <- page$markdown
  for (table in page$tables) {
    link <- paste0("[", table$id, "](", table$id, ")")
    # not sub(): the content of a table may have backslashes
    parts <- strsplit(paste0(markdown, " "), link, fixed = TRUE)[[1]]
    markdown <- paste(parts, collapse = table$content)
    markdown <- substr(markdown, 1, nchar(markdown) - 1)
  }
  markdown
}

check_ocr <- function(x, arg = caller_arg(x), error_call = caller_env()) {
  if (!inherits(x, "gagnant_ocr")) {
    cli::cli_abort(
      "{.arg {arg}} must be a result of {.fn ocr}, not {.obj_type_friendly {x}}.",
      call = error_call
    )
  }
}

#' @export
print.gagnant_ocr <- function(x, ...) {
  images <- sum(lengths(lapply(x$pages, `[[`, "images")))
  cat("<gagnant_ocr>", attr(x, "source"), "\n")
  cat(
    plural(length(x$pages), "page"), ", ",
    plural(images, "figure"), ", ",
    plural(nchar(ocr_markdown(x)), "character"),
    " [", x$model, "]\n",
    sep = ""
  )

  text <- trimws(gsub("\\s+", " ", ocr_markdown(x)))
  if (nzchar(text)) {
    cat(cli::ansi_strtrim(text, cli::console_width()), "\n", sep = "")
  }
  invisible(x)
}
