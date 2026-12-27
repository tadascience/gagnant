# Files stored by Mistral

Upload files to Mistral, and manage them.
[`ocr()`](https://tada.science/gagnant/reference/ocr.md) uploads and
deletes files by itself, so these functions are only needed to keep
files or to use them several times.

- `file_upload()` uploads a file.

- `file_list()` lists the files that your organisation has uploaded.

- `file_get()` retrieves the description of a file.

- `file_download()` downloads its content.

- `file_url()` creates a temporary URL. Anyone who has it can read the
  file.

- `file_delete()` deletes the file.

Files stay on Mistral's servers until they are deleted or expire.

## Usage

``` r
file_upload(
  path,
  purpose = "ocr",
  visibility = c("workspace", "user"),
  expiry = NULL
)

file_list(
  purpose = NULL,
  search = NULL,
  source = NULL,
  sample_type = NULL,
  mimetypes = NULL,
  max = Inf
)

file_get(file)

file_download(file, path, overwrite = FALSE)

file_url(file, expiry = 24)

file_delete(file)
```

## Arguments

- path:

  For `file_upload()`, the file to upload, of at most 512 MB. For
  `file_download()`, where to save the content.

- purpose:

  What the file is for: `"ocr"`, `"batch"`, `"fine-tune"` or
  `"agentic_safety"`.

- visibility:

  Who can see the file: everyone in the `"workspace"`, or only the
  `"user"`.

- expiry:

  A number of hours. For `file_upload()`, when Mistral deletes the file,
  from 1 to 336: by default, it is kept. For `file_url()`, when the URL
  stops working, from 1 to 168.

- search, source, sample_type, mimetypes:

  Only list the files that match. All but `search` accept several
  values.

- max:

  Maximum number of files to list.

- file:

  A file, from `file_upload()`, `file_get()` or the `file` column of
  `file_list()`. The identifier of a file also works.

- overwrite:

  Replace `path` if it exists?

## Value

- `file_upload()` and `file_get()`: a `gagnant_file` object, a list with
  the fields that the API returned.

- `file_list()`: a tibble with one row per file. The `file` column holds
  the `gagnant_file` objects.

- `file_download()`: `path`, invisibly.

- `file_url()`: a string.

- `file_delete()`: `NULL`, invisibly.

## Examples

``` r
if (FALSE) { # \dontrun{
file <- file_upload("report.pdf")
ocr(file)
file_url(file, expiry = 1)
file_delete(file)

# delete the files uploaded for OCR
uploaded <- file_list(purpose = "ocr")
for (file in uploaded$file) file_delete(file)
} # }
```
