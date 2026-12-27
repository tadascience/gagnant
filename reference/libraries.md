# Libraries of documents, searched by Mistral

**Experimental**: Mistral presents this part of its API as beta.
Libraries are searched during a
[conversation](https://tada.science/gagnant/reference/conversations.md),
a part of the API that Mistral is about to deprecate. For code that has
to last, use
[`tool_ocr()`](https://tada.science/gagnant/reference/tool_ocr.md) or
give the result of
[`ocr()`](https://tada.science/gagnant/reference/ocr.md) to
[`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md).

A library is a set of documents that Mistral stores and searches. Give
it to
[`conversation_start()`](https://tada.science/gagnant/reference/conversations.md)
for the model to answer from the documents.

- `library_create()` creates a library, and `library_delete()` deletes
  it with all its documents.

- `library_upload()` adds documents: files, or all those of a folder.

- `library_wait()` waits until the documents are processed. **A document
  cannot be searched before that.**

- `library_documents()` lists the documents.

- `library_text()` gives the text that Mistral extracted from a
  document.

- `library_remove()` deletes one document.

- `library_list()` lists the libraries, and `library_get()` retrieves
  one.

## Usage

``` r
library_create(name, description = NULL, owner = NULL, chunk_size = NULL)

library_list(search = NULL, max = Inf)

library_get(library)

library_delete(library)

library_upload(library, path)

library_documents(library, search = NULL, max = Inf)

library_wait(library, timeout = 600, interval = 2)

library_text(document)

library_remove(document)
```

## Arguments

- name:

  A name for the library.

- description:

  What the library is about.

- owner:

  Who owns the library: the `"workspace"`, or only the `"user"`. By
  default, Mistral decides.

- chunk_size:

  Size of the pieces that documents are split into for the search: a
  number of characters, from 256 to 32768. By default, Mistral decides.

- search:

  Only list what has this text in its name.

- max:

  Maximum number of libraries or documents to list.

- library:

  A library, from `library_create()`, `library_get()` or the `library`
  column of `library_list()`. The identifier of a library also works.

- path:

  Paths of files and folders to upload.

- timeout:

  Maximum time to wait, in seconds. It is an error if some documents are
  not processed by then. They continue to be processed.

- interval:

  Time between two checks, in seconds.

- document:

  A document, from the `document` column of `library_documents()` or
  `library_upload()`.

## Value

- `library_create()` and `library_get()`: a `gagnant_library` object, a
  list with the fields that the API returned.

- `library_upload()`, `library_documents()` and `library_wait()`: a
  tibble with one row per document, and the columns `id`, `name`,
  `status`, `pages`, `size`, `summary`, `created_at` and `document`,
  which holds the objects. `library_wait()` returns it invisibly, with a
  warning if some documents could not be processed.

- `library_list()`: a tibble with one row per library. The `library`
  column holds the objects.

- `library_text()`: a string.

- `library_delete()` and `library_remove()`: `NULL`, invisibly.

## Who can see a library

According to the reference of the API, a library created with an API key
is **shared with the whole workspace** by default. With
`owner = "user"`, it is private. Only some keys can create private
libraries.

Documents stay on Mistral's servers until they are deleted.

## Searches

During a conversation, the model searches the library when it finds it
useful. This happens at Mistral, without asking first. It only has
access to the libraries that you give.

## Uploading a folder

`library_upload()` takes the documents of a folder and of its
subfolders: PDF, Office and OpenDocument files, images, and text files
with the extension `txt`, `md` or `csv`. It leaves out the other files,
hidden files, and symbolic links that lead outside of the folder. A file
given by its own path is always uploaded.

## Examples

``` r
if (FALSE) { # \dontrun{
lib <- library_create("Annual reports")
library_upload(lib, "reports")
library_wait(lib)

conv <- conversation_start("Compare revenue across years", library = lib)
chat_text(conv)
chat_sources(conv)

docs <- library_documents(lib)
library_text(docs$document[[1]])

library_delete(lib)
} # }
```
