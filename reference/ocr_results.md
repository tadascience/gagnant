# Work with the result of OCR

- `ocr_markdown()` gives the whole document as one string.

- `ocr_pages()` gives a tibble with one row per page.

- `ocr_save_images()` saves the figures to files.

Tables that were extracted separately, with the `table_format` argument
of [`ocr()`](https://tada.science/gagnant/reference/ocr.md), are put
back where they were in the text.

## Usage

``` r
ocr_markdown(x, page_markers = FALSE)

ocr_pages(x)

ocr_save_images(x, dir, overwrite = FALSE)
```

## Arguments

- x:

  A result of [`ocr()`](https://tada.science/gagnant/reference/ocr.md).

- page_markers:

  Mark where each page starts and ends?

- dir:

  Directory where to save the figures. It is created if needed.

- overwrite:

  Replace files that exist?

## Value

- `ocr_markdown()`: a string.

- `ocr_pages()`: a tibble with the columns `page`, counted from 1,
  `markdown`, `header`, `footer`, `width`, `height`, `dpi`, and the
  list-columns `images`, `tables` and `hyperlinks`.

- `ocr_save_images()`: a tibble with the columns `page`, `id` and
  `path`, invisibly.

## Using a document in a chat

`ocr_markdown(page_markers = TRUE)` gives text to send to a model, with
gagnant or with another package such as
[ellmer](https://ellmer.tidyverse.org). Each page is between
`<page number="3">` and `</page>`, so that the model can say which page
its answer comes from.

Chats usually send their whole history with each message, so a long
document counts in the tokens of every turn. To limit this, only process
the `pages` you need, or start a new chat for unrelated questions.

## Examples

``` r
if (FALSE) { # \dontrun{
doc <- ocr("report.pdf", include_image_base64 = TRUE)
writeLines(ocr_markdown(doc), "report.md")
ocr_pages(doc)
# the markdown refers to figures by name, so save them next to it
ocr_save_images(doc, ".")

# text to send to a model, for example with the chat() method of an ellmer chat
text <- ocr_markdown(doc, page_markers = TRUE)
} # }
```
