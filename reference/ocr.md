# Extract the text of a document

`ocr()` sends a document to Mistral, and returns its content as
markdown, page by page.

## Usage

``` r
ocr(
  document,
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
  bbox_annotation_format = NULL
)
```

## Arguments

- document:

  The path of a file, a URL starting with `http://` or `https://`, or a
  file from
  [`file_upload()`](https://tada.science/gagnant/reference/files.md). A
  string is never treated as the identifier of a file: use
  [`file_get()`](https://tada.science/gagnant/reference/files.md) for
  that.

- ...:

  These dots are for future extensions and must be empty.

- model:

  The OCR model.

- pages:

  The pages to process, as numbers starting from 1. All of them by
  default. The API counts from 0: `ocr()` converts.

- keep:

  Keep the uploaded file on Mistral's servers? Only used when `document`
  is a path.

- include_image_base64:

  Return the figures found in the document? Needed by
  [`ocr_save_images()`](https://tada.science/gagnant/reference/ocr_results.md).

- image_limit, image_min_size:

  Maximum number of figures to extract, and their minimum width and
  height.

- table_format:

  Extract tables separately, as `"markdown"` or `"html"`. By default
  they are part of the text.

- extract_header, extract_footer:

  Extract the header and footer of the pages separately, and remove them
  from the text?

- include_blocks:

  Return the position of each block of content?

- confidence_scores_granularity:

  Return confidence scores for each `"page"`, `"block"` or `"word"`.

- document_annotation_format, bbox_annotation_format,
  document_annotation_prompt:

  Extract structured data from the document, or from each figure. The
  formats are lists, sent as they are:
  `list(type = "json_schema", json_schema = list(name = , schema = ))`.

## Value

A `gagnant_ocr` object: a list with the fields that the API returned.
Use
[`ocr_markdown()`](https://tada.science/gagnant/reference/ocr_results.md)
and
[`ocr_pages()`](https://tada.science/gagnant/reference/ocr_results.md)
to work with it. In the list itself, the `index` of a page counts from
0.

## Where the document goes

A local file is uploaded to Mistral, processed, then deleted from their
servers, even when processing fails. When the deletion fails, a warning
gives the identifier of the file, for
[`file_delete()`](https://tada.science/gagnant/reference/files.md). With
`keep = TRUE` the file is not deleted, and its identifier is reported.

Meanwhile, only you can see the file. If R stops before the file is
deleted, Mistral deletes it after an hour.

With the `MISTRAL_REGION` environment variable, nothing is uploaded: the
document is in the request. See
[regions](https://tada.science/gagnant/reference/regions.md).

A file that you uploaded yourself with
[`file_upload()`](https://tada.science/gagnant/reference/files.md) is
never deleted.

## Documents

PDF, images, Office documents and text files, among others, of at most
50 MB and 1,000 pages. EPUB, DOC and EML files cannot be uploaded: give
their URL. A URL is treated as an image when its path ends with the
extension of one.

## See also

[`ocr_markdown()`](https://tada.science/gagnant/reference/ocr_results.md)
to use the result in a chat.

## Examples

``` r
if (FALSE) { # \dontrun{
doc <- ocr("report.pdf")
doc
ocr_pages(doc)

# only the first two pages, with their figures
ocr("report.pdf", pages = 1:2, include_image_base64 = TRUE)

# upload once, use several times
file <- file_upload("report.pdf")
ocr(file, pages = 1)
ocr(file, pages = 2)
file_delete(file)
} # }
```
