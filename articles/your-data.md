# Where your data goes

Each function that uses the Mistral API sends something to Mistral’s
servers. This article says what is sent, what stays there, and how to
delete it.

It describes gagnant, and Mistral’s documentation in December 2026. It
is not legal advice: for the rules that apply to your organization, read
[Mistral’s terms](https://mistral.ai/terms) and its [Trust
Center](https://trust.mistral.ai/).

## In short

| You use | What is sent | What stays until it is deleted |
|----|----|----|
| [`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md), [`code_complete()`](https://tada.science/gagnant/reference/code_complete.md) | The whole chat, each time: messages, text of documents, results of tools | Nothing that you can list |
| [`embeddings()`](https://tada.science/gagnant/reference/embeddings.md), [`moderate()`](https://tada.science/gagnant/reference/moderate.md) | The texts | Nothing that you can list |
| [`speak()`](https://tada.science/gagnant/reference/speak.md), [`transcribe()`](https://tada.science/gagnant/reference/transcribe.md) | The text, or the audio | Nothing that you can list |
| [`ocr()`](https://tada.science/gagnant/reference/ocr.md), [`tool_ocr()`](https://tada.science/gagnant/reference/tool_ocr.md) | The document | Nothing: the uploaded file is deleted |
| [`file_upload()`](https://tada.science/gagnant/reference/files.md), `ocr(keep = TRUE)` | The file | The file |
| [`batch_chat()`](https://tada.science/gagnant/reference/batch.md), [`batch_ocr()`](https://tada.science/gagnant/reference/batch.md) | All the requests, with the text of the documents | The requests and the results |
| [`conversation_start()`](https://tada.science/gagnant/reference/conversations.md) | What is new, each time | The whole history |
| [`library_upload()`](https://tada.science/gagnant/reference/libraries.md) | The files | The files and their text |
| [`index_add()`](https://tada.science/gagnant/reference/search_index.md) | The text of the documents | The text, and its embeddings |
| [`prompt_create()`](https://tada.science/gagnant/reference/prompts.md), [`skill_create()`](https://tada.science/gagnant/reference/skills.md) | The content | The content, with all its versions |
| [`workflow_start()`](https://tada.science/gagnant/reference/workflows.md) | The input | The execution, with its input and its result |

“Nothing that you can list” does not mean that Mistral keeps nothing:
see [below](#what-mistral-keeps-on-its-side).

gagnant itself collects nothing, and only sends requests to Mistral.
They say that they come from gagnant, with its version. Your API key is
sent to Mistral to identify you, and does not appear in printed requests
or in errors.

## Documents

[`ocr()`](https://tada.science/gagnant/reference/ocr.md) uploads a local
file, asks for its text, then deletes the file, also when there is an
error. If the file cannot be deleted, a warning gives its identifier. In
the meantime, only you can see it. If R stops before the end, Mistral
deletes the file after an hour.

A file from
[`file_upload()`](https://tada.science/gagnant/reference/files.md) or
`ocr(keep = TRUE)` stays until you delete it, and the members of your
workspace at Mistral can see it. For a file that only you can see, and
that Mistral deletes after a day:

``` r

file <- file_upload("report.pdf", visibility = "user", expiry = 24)
```

With a URL, nothing is uploaded: Mistral downloads the document.

With [`tool_ocr()`](https://tada.science/gagnant/reference/tool_ocr.md),
the model chooses the files to read, in the folder that you gave. It
sees the names of all the documents of this folder. Only the files that
it reads are uploaded, then deleted.

## Look at what is there, and delete it

``` r

file_list()
batch_list()
conversation_list()
library_list()
index_list()
prompt_list()
skill_list()
```

Each one has a function to delete:

``` r

file_delete(file)
batch_delete(job) # with the files of its requests and its results
conversation_delete(conv)
library_delete(library) # with its documents
index_delete(index) # with its documents
prompt_delete(prompt)
skill_delete(skill)
```

For example, to delete the files that were uploaded for OCR more than a
week ago:

``` r

files <- file_list(purpose = "ocr")
old <- files$file[files$created_at < Sys.time() - 7 * 24 * 60 * 60]
for (file in old) file_delete(file)
```

The list has the files of your workspace, which can include those of
your colleagues: look at it first.

[`file_url()`](https://tada.science/gagnant/reference/files.md) makes a
link that works without a key, for 24 hours by default. Anyone who has
the link can read the file until then.

A chat from
[`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md)
is in your R session. If you save it, for example with
[`saveRDS()`](https://rdrr.io/r/base/readRDS.html), the file has all the
messages and the text of the documents.

## What Mistral keeps on its side

These settings are in your Mistral account, not in gagnant:

- **Training.** Your data can be used to improve the models, depending
  on your plan and your settings. [How to opt
  out](https://help.mistral.ai/en/articles/455207-can-i-opt-out-of-my-input-or-output-data-being-used-for-training).
- **Zero data retention.** On request, Mistral does not keep the inputs
  and the outputs of chat, code completion, embeddings, moderation, OCR,
  speech and transcription. It [does not
  cover](https://docs.mistral.ai/admin/monitor-comply/zero-data-retention)
  files, batches, conversations and libraries, nor models in preview. As
  [`ocr()`](https://tada.science/gagnant/reference/ocr.md) uploads local
  files, they are outside of it until they are deleted, except with
  `MISTRAL_REGION`.
- **Region.** By default, gagnant uses `api.mistral.ai`, and Mistral
  does not commit to a place for its requests. See the next section.

## In the European Union or in the United States

With the `MISTRAL_REGION` environment variable, all the requests go to
an address where the models run in one region, `"eu"` or `"us"`:

``` r

Sys.setenv(MISTRAL_REGION = "eu")
```

Nothing is then sent to another address: what is not available in the
region is an error.
[`ocr()`](https://tada.science/gagnant/reference/ocr.md) puts local
documents in its requests, so nothing is uploaded. What Mistral has to
keep, such as conversations, libraries and search indexes, is not
available. The [help](https://tada.science/gagnant/reference/regions.md)
has the details.

## To send less

- Remove what is not needed before you send it: names, addresses, pages.
  `ocr(pages = )` only processes some pages, but the whole file is
  uploaded.
- Prefer
  [`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md)
  to a conversation: the history stays in R.
- When you use a batch, a library or an index, delete it when you have
  the results.
