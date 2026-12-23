#' Use a document in an ellmer chat
#'
#' @description
#' * `as_content()` gives the text of a document, for the `$chat()` method of an
#'   [ellmer](https://ellmer.tidyverse.org) chat with any provider.
#' * `as_contents()` gives the text and the figures, as a list to splice with
#'   `!!!`. The figures must have been requested with
#'   `ocr(include_image_base64 = TRUE)`, and the model must accept images.
#'
#' Each page starts with a marker such as `<page number="3">`, so that the model
#' can say which page its answer comes from.
#'
#' @section The document is sent again on every turn:
#' It becomes part of the history of the chat, and the whole history is sent to
#' the provider of the chat with each message. A long document therefore counts
#' in the tokens of every turn. To limit this, only process the `pages` you
#' need, or start a new chat for unrelated questions.
#'
#' @param x A result of [ocr()].
#' @param ... These dots are for future extensions and must be empty.
#'
#' @return
#' * `as_content()`: an [ellmer::ContentText] object.
#' * `as_contents()`: a list of [ellmer::ContentText] and
#'   [ellmer::ContentImageInline] objects, with figures after the text of their
#'   page.
#' @export
#' @examplesIf FALSE
#' chat <- ellmer::chat_mistral()
#'
#' doc <- ocr("report.pdf")
#' chat$chat("What are the main findings? Cite the pages.", as_content(doc))
#'
#' doc <- ocr("report.pdf", include_image_base64 = TRUE)
#' chat$chat("Describe the figures.", !!!as_contents(doc))
as_content <- function(x, ...) {
  UseMethod("as_content")
}

#' @export
as_content.gagnant_ocr <- function(x, ...) {
  check_dots_empty()
  check_installed("ellmer", "to use a document in a chat.")
  text <- c(document_open(x), page_texts(x), "</document>")
  ellmer::ContentText(paste(text, collapse = "\n\n"))
}

#' @rdname as_content
#' @export
as_contents <- function(x, ...) {
  UseMethod("as_contents")
}

#' @export
as_contents.gagnant_ocr <- function(x, ...) {
  check_dots_empty()
  check_installed("ellmer", "to use a document in a chat.")
  figures <- ocr_figures(x)
  numbers <- page_number(x$pages)
  texts <- page_texts(x)

  contents <- list(ellmer::ContentText(document_open(x)))
  for (i in seq_along(numbers)) {
    contents <- c(contents, list(ellmer::ContentText(texts[[i]])))
    on_page <- figures[figures$page == numbers[[i]], ]
    for (j in seq_len(nrow(on_page))) {
      contents <- c(contents, list(
        ellmer::ContentText(paste0("Figure ", on_page$id[[j]], ", page ", numbers[[i]], ":")),
        ellmer::ContentImageInline(on_page$type[[j]], on_page$data[[j]])
      ))
    }
  }
  c(contents, list(ellmer::ContentText("</document>")))
}

document_open <- function(x) {
  source <- attr(x, "source")
  if (is.null(source)) "<document>" else paste0("<document source=\"", source, "\">")
}

page_texts <- function(x) {
  pages <- ocr_pages(x)
  sprintf("<page number=\"%d\">\n%s\n</page>", pages$page, pages$markdown)
}
