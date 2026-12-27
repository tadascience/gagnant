# Send many requests at once, for half the price

A batch is a set of requests that Mistral processes when it has time,
usually within minutes, and in 24 hours at most by default. According to
Mistral, it costs half the price.

- `batch_chat()` asks many prompts, as
  [`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md)
  does for one.

- `batch_ocr()` reads many documents, as
  [`ocr()`](https://tada.science/gagnant/reference/ocr.md) does for one.

- `batch_create()` is for the other endpoints.

- `batch_wait()` waits until a job is finished.

- `batch_results()` gives the results, in the order of the inputs.

- `batch_list()` lists the jobs, and `batch_get()` retrieves one with
  its current status.

- `batch_cancel()` stops a job. What is already processed is paid for.

- `batch_delete()` deletes a job, with its requests and its results.

## Usage

``` r
batch_chat(
  prompts,
  ...,
  system = NULL,
  schema = NULL,
  model = "mistral-small-latest",
  temperature = NULL,
  max_tokens = NULL,
  options = list(),
  timeout_hours = 24
)

batch_ocr(documents, ..., model = "mistral-ocr-latest", timeout_hours = 24)

batch_create(requests, endpoint, model, timeout_hours = 24)

batch_get(job)

batch_wait(job, timeout = Inf, interval = 5)

batch_results(job)

batch_list(max = Inf)

batch_cancel(job)

batch_delete(job)
```

## Arguments

- prompts:

  The prompts: a character vector, or a list. An element of a list can
  itself be a list, with a prompt and its own context, such as
  `list(doc, "What is the title?")`. Names identify the results.

- ...:

  \<[`dynamic-dots`](https://rlang.r-lib.org/reference/dyn-dots.html)\>
  For `batch_chat()`, context for all the prompts, as in
  [`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md).
  For `batch_ocr()`, other arguments of
  [`ocr()`](https://tada.science/gagnant/reference/ocr.md), such as
  `pages`.

- system:

  Instructions for the model: a string. They replace those of a previous
  reply.

- schema:

  A [JSON schema](https://json-schema.org), for a reply with structured
  data: a string of JSON, or the same as an R list. See the section
  below.

- model:

  The model to use. See
  [`models()`](https://tada.science/gagnant/reference/models.md).

- temperature:

  Higher values make the reply more random. The API recommends values
  between 0 and 0.7.

- max_tokens:

  Maximum number of tokens in the reply.

- options:

  A named list of other fields of the request, such as `top_p`, `stop`,
  `random_seed` or `reasoning_effort`. See the [API
  reference](https://docs.mistral.ai/api/endpoint/chat).

- timeout_hours:

  Number of hours after which Mistral stops the job.

- documents:

  The documents: a character vector of paths and URLs, a folder, or a
  list that can also have files from
  [`file_upload()`](https://tada.science/gagnant/reference/files.md).
  Local documents are sent inside of the batch. Names identify the
  results.

- requests:

  A list with the body of each request, in the format of the endpoint.
  Names identify the results.

- endpoint:

  The endpoint, such as `"/v1/embeddings"` or `"/v1/moderations"`.

- job:

  A job, from one of these functions or from the `job` column of
  `batch_list()`. The identifier of a job also works.

- timeout:

  Maximum time to wait, in seconds. The job continues after that.

- interval:

  Time between two checks, in seconds.

- max:

  Maximum number of jobs to list.

## Value

- `batch_chat()`, `batch_ocr()`, `batch_create()`, `batch_get()`,
  `batch_cancel()` and `batch_wait()`: a `gagnant_batch` object, a list
  with the fields that the API returned. `batch_wait()` returns it
  invisibly, with a warning if the job did not succeed.

- `batch_results()`: a tibble with one row per request, and the columns
  `id`, `result` and `error`. `result` is a list-column with the same
  objects as from
  [`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md),
  [`ocr()`](https://tada.science/gagnant/reference/ocr.md),
  [`embeddings()`](https://tada.science/gagnant/reference/embeddings.md)
  or
  [`transcribe()`](https://tada.science/gagnant/reference/transcribe.md),
  and lists for other endpoints. When a request failed, `result` is
  `NULL` and `error` says why.

- `batch_list()`: a tibble with one row per job. The `job` column holds
  the objects.

- `batch_delete()`: `NULL`, invisibly.

## In another session

Everything is at Mistral, so R does not have to stay open. Later, find
the job with `batch_list()`, or with its identifier:

    batch_results("7a1b...")

## What Mistral keeps

The requests, with the content of the documents, and the results stay on
Mistral's servers. Delete them with `batch_delete()` when you have the
results.

## Examples

``` r
if (FALSE) { # \dontrun{
job <- batch_chat(
  c(lyon = "Describe Lyon.", nantes = "Describe Nantes."),
  system = "Answer in one sentence."
)
batch_wait(job)
results <- batch_results(job)
chat_text(results$result[[1]])
batch_delete(job)

# all the documents of a folder
job <- batch_ocr("reports")
batch_wait(job)
docs <- batch_results(job)
ocr_markdown(docs$result[[1]])
batch_delete(job)
} # }
```
