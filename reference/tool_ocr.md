# Let a model read the documents of a folder

`tool_ocr()` creates a tool for
[`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md).
With it, a model can list the documents of one folder, and read the ones
it needs.

## Usage

``` r
tool_ocr(dir, ..., max_pages = 20)
```

## Arguments

- dir:

  The folder with the documents.

- ...:

  \<[`dynamic-dots`](https://rlang.r-lib.org/reference/dyn-dots.html)\>
  Other arguments of
  [`ocr()`](https://tada.science/gagnant/reference/ocr.md), such as
  `model` or `table_format`.

- max_pages:

  Maximum number of pages to give to the model at a time. It is told how
  many there are, and can ask for others.

## Value

A tool, as from
[`tool_function()`](https://tada.science/gagnant/reference/chat_tools.md),
named `read_document`.

## What is sent to Mistral

The names of the documents in `dir` and its subfolders are sent when the
model asks for the list. When it reads a document, **the file is
uploaded to Mistral**, processed by
[`ocr()`](https://tada.science/gagnant/reference/ocr.md), then deleted
from their servers. The text of the pages then stays in the messages of
the chat.

With
[`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md),
nothing is sent before
[`chat_tool_results()`](https://tada.science/gagnant/reference/chat_tools.md):
[`chat_tool_calls()`](https://tada.science/gagnant/reference/chat_tools.md)
shows which document the model wants to read. Only put in `dir` what the
model may see.

## Which files can be read

Only documents inside `dir`: PDF, Office and OpenDocument files, images,
and text files with the extension `txt`, `md` or `csv`. Hidden files are
left out, and so are symbolic links that lead outside of `dir`.

## Help the model choose

The model chooses from the names of the files, and nothing else: a name
such as `emperor-penguin-1888.pdf` says more than `sclater-1888.pdf`. It
may also answer without looking, so say that there are documents, in the
prompt or in `system`:

    chat_complete(
      "How heavy was the largest emperor penguin?",
      system = "Answer from the documents. Use the tool to find and read them.",
      tools = tool_ocr("penguins")
    )

After each document, the tool tells the model to read another one if the
answer is not there, as long as there are some that it has not read. It
can still choose the wrong one, or stop too early:
[`chat_tool_calls()`](https://tada.science/gagnant/reference/chat_tools.md)
shows what it reads. When you know which document has the answer, use
[`ocr()`](https://tada.science/gagnant/reference/ocr.md) instead.

## Cost

Each document is processed once, with all its pages, the first time that
the model reads it. The result is kept in memory by the tool: keep using
the same one, rather than calling `tool_ocr()` again. A file that has
changed is processed again. When the answer is in none of the documents,
the model may read all of them.

## With ellmer

The tool is an R function, with the arguments `path` and `pages`. ellmer
runs the tools as soon as the model asks for them:

    read_document <- tool_ocr("reports")
    chat$register_tool(ellmer::tool(
      read_document,
      name = "read_document",
      description = "Read a document. Without a path, list the documents.",
      arguments = list(
        path = ellmer::type_string("Path of the document", required = FALSE),
        pages = ellmer::type_array(ellmer::type_integer(), required = FALSE)
      )
    ))

## Examples

``` r
if (FALSE) { # \dontrun{
reports <- tool_ocr("reports")

reply <- chat_complete("Which report mentions Lyon?", tools = reports)
chat_tool_calls(reply)

# repeat this until the model has what it needs
reply <- reply |>
  chat_tool_results(reports) |>
  chat_complete(tools = reports)
} # }
```
