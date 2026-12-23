#' Let a model read the documents of a folder
#'
#' `tool_ocr()` creates a tool for [chat_complete()]. With it, a model can list
#' the documents of one folder, and read the ones it needs.
#'
#' @section What is sent to Mistral:
#' The names of the documents in `dir` and its subfolders are sent when the model
#' asks for the list. When it reads a document, **the file is uploaded to
#' Mistral**, processed by [ocr()], then deleted from their servers. The text of
#' the pages then stays in the messages of the chat.
#'
#' With [chat_complete()], nothing is sent before [chat_tool_results()]:
#' [chat_tool_calls()] shows which document the model wants to read. Only put in
#' `dir` what the model may see.
#'
#' @section Which files can be read:
#' Only documents inside `dir`: PDF, Office and OpenDocument files, images, and
#' text files with the extension `txt`, `md` or `csv`. Hidden files are left out,
#' and so are symbolic links that lead outside of `dir`.
#'
#' @section Cost:
#' Each document is processed once, with all its pages, the first time that the
#' model reads it. The result is kept in memory by the tool: keep using the same
#' one, rather than calling `tool_ocr()` again. A file that has changed is
#' processed again.
#'
#' @section With ellmer:
#' The tool is an R function, with the arguments `path` and `pages`. ellmer runs
#' the tools as soon as the model asks for them:
#'
#' ```r
#' read_document <- tool_ocr("reports")
#' chat$register_tool(ellmer::tool(
#'   read_document,
#'   name = "read_document",
#'   description = "Read a document. Without a path, list the documents.",
#'   arguments = list(
#'     path = ellmer::type_string("Path of the document", required = FALSE),
#'     pages = ellmer::type_array(ellmer::type_integer(), required = FALSE)
#'   )
#' ))
#' ```
#'
#' @param dir The folder with the documents.
#' @param ... <[`dynamic-dots`][rlang::dyn-dots]> Other arguments of [ocr()],
#'   such as `model` or `table_format`.
#' @param max_pages Maximum number of pages to give to the model at a time. It is
#'   told how many there are, and can ask for others.
#'
#' @return A tool, as from [tool_function()], named `read_document`.
#' @export
#' @examplesIf FALSE
#' reports <- tool_ocr("reports")
#'
#' reply <- chat_complete("Which report mentions Lyon?", tools = reports)
#' chat_tool_calls(reply)
#'
#' # repeat this until the model has what it needs
#' reply <- reply |>
#'   chat_tool_results(reports) |>
#'   chat_complete(tools = reports)
tool_ocr <- function(dir, ..., max_pages = 20) {
  check_string(dir)
  if (!dir.exists(dir)) {
    cli::cli_abort("{.arg dir} must be a folder that exists, not {.path {dir}}.")
  }
  if (!is_scalar_integerish(max_pages, finite = TRUE) || max_pages < 1) {
    cli::cli_abort("{.arg max_pages} must be a whole number, at least 1.")
  }
  options <- list2(...)
  allowed <- setdiff(names(formals(ocr)), c("document", "...", "pages"))
  if (length(options) && (!is_named(options) || !all(names(options) %in% allowed))) {
    cli::cli_abort("Arguments in {.arg ...} must be arguments of {.fn ocr}, other than {.arg document} and {.arg pages}.")
  }

  # a later change of the working directory must not change the folder
  dir <- real_path(dir)
  cache <- new.env(parent = emptyenv())

  read_document <- function(path = NULL, pages = NULL) {
    documents <- list_documents(dir)
    if (is.null(path)) {
      return(document_list(names(documents)))
    }
    file <- find_document(path, documents, dir)

    key <- paste(file, tools::md5sum(file))
    if (is.null(cache[[key]])) {
      cache[[key]] <- do.call(ocr, c(list(file), options), quote = TRUE)
    }
    source <- names(documents)[match(file, documents)]
    document_pages(cache[[key]], source, pages, max_pages)
  }

  tool_function(
    read_document,
    description = paste(
      "Read a document, as text with a marker around each page.",
      "Without a path, list the documents that can be read."
    ),
    parameters = list(
      type = "object",
      properties = list(
        path = list(type = "string", description = "Path of the document, as given by the list"),
        pages = list(
          type = "array",
          items = list(type = "integer"),
          description = paste0("Pages to read, counted from 1, at most ", max_pages, ". By default, the first ones.")
        )
      ),
      additionalProperties = FALSE
    )
  )
}

# The paths that can be read, named with what the model sees. Comparing real
# paths leaves out the links that lead elsewhere.
list_documents <- function(dir) {
  extensions <- "[.](pdf|docx|odt|pptx?|xlsx|csv|txt|md|jpe?g|png|avif|tiff?|gif|hei[fc]|bmp|webp)$"
  names <- list.files(dir, pattern = extensions, recursive = TRUE, ignore.case = TRUE)
  paths <- real_path(file.path(dir, names))
  inside <- startsWith(paths, paste0(sub("/+$", "", dir), "/")) & grepl(extensions, paths, ignore.case = TRUE)
  set_names(paths[inside], names[inside])
}

real_path <- function(path) {
  normalizePath(path, winslash = "/", mustWork = FALSE)
}

# Only what is in the list can be read. The error is the same for all other paths,
# so that it does not tell which files exist elsewhere.
find_document <- function(path, documents, dir) {
  found <- if (is_string(path)) match(sub("^([.]/)+", "", path), names(documents)) else NA
  if (is.na(found)) {
    cli::cli_abort("There is no such document. Call this tool without a path to list the documents.")
  }
  documents[[found]]
}

document_list <- function(names) {
  if (length(names) == 0) {
    return("There are no documents.")
  }
  paste(c("Documents:", paste("-", names)), collapse = "\n")
}

document_pages <- function(doc, source, pages, max_pages) {
  all <- ocr_pages(doc)$page
  if (length(pages) == 0) {
    pages <- utils::head(all, max_pages)
  }
  if (!is_integerish(pages) || !all(pages %in% all)) {
    cli::cli_abort("This document has {length(all)} page{?s}: {.arg pages} must be among them.")
  }
  pages <- unique(pages)
  if (length(pages) > max_pages) {
    cli::cli_abort("At most {max_pages} page{?s} can be read at a time.")
  }

  text <- ocr_document_text(doc, source, pages)
  if (length(pages) < length(all)) {
    text <- paste0(text, "\n\nThis is ", length(pages), " of ", plural(length(all), "page"), ". Use `pages` to read others.")
  }
  text
}
