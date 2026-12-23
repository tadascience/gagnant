# gagnant

gagnant is an **unofficial** R client for the [Mistral AI
API](https://docs.mistral.ai/api). It is not affiliated with, nor
endorsed by, Mistral AI.

Use Mistral from R: read documents, chat, search, transcribe, and send
many requests in batches. The package stands on its own, and its results
are plain R objects that work with other packages. An
[article](https://tada.science/gagnant/articles/coverage.html) lists the
parts of the API that have functions, and those that do not.

## Installation

You can install the development version of gagnant from GitHub with:

``` r

pak::pak("tadascience/gagnant")
```

gagnant needs an API key from Mistral, in the `MISTRAL_API_KEY`
environment variable.

To have your data processed in the European Union or in the United
States, set `MISTRAL_REGION` to `eu` or `us`: see
[`?regions`](https://tada.science/gagnant/reference/regions.md).

## From a scanned PDF to a chat

[`ocr()`](https://tada.science/gagnant/reference/ocr.md) reads a
document: a file, or a URL as here with a paper from arXiv.

``` r

library(gagnant)

doc <- ocr("https://arxiv.org/pdf/2201.04234", pages = 1:4)
doc
#> <gagnant_ocr> https://arxiv.org/pdf/2201.04234
#> 4 pages, 1 figure, 18,439 characters [mistral-ocr-latest]
#> arXiv:2201.04234v3 [cs.LG] 15 Oct 2022 Published as a conference paper at ICLR …
```

[`ocr_pages()`](https://tada.science/gagnant/reference/ocr_results.md)
turns the result into a tibble, with one row per page:

``` r

pages <- ocr_pages(doc)
pages
#> # A tibble: 4 × 10
#>    page markdown       header footer width height   dpi images tables hyperlinks
#>   <int> <chr>          <chr>  <chr>  <int>  <int> <int> <list> <list> <list>
#> 1     1 "arXiv:2201.0… <NA>   <NA>     791   1023    93 <list> <list> <chr [6]>
#> 2     2 "Published as… <NA>   <NA>     791   1023    93 <list> <list> <chr [0]>
#> 3     3 "Published as… <NA>   <NA>     791   1023    93 <list> <list> <chr [0]>
#> 4     4 "Published as… <NA>   <NA>     791   1023    93 <list> <list> <chr [0]>

# which pages mention a word?
pages$page[grepl("ImageNet", pages$markdown)]
#> [1] 1 3
```

Then ask about it. Pages are marked, so that the model can say which
page its answer comes from:

``` r

reply <- doc |> chat_complete("What is the main finding? Cite the page.")
reply
#> <gagnant_chat> mistral-small-latest, 5,018 tokens
#> The main finding of the paper is the introduction of a simple and effective
#> method called **Average Thresholded Confidence (ATC)** for predicting a model's
#> accuracy on an unlabeled target domain using only labeled source data and
#> unlabeled target data. [...]
#>
#> This finding is summarized on **page 1** in the abstract and **page 2** in the
#> introduction, where the authors state: [...]
```

The reply is shortened here. To continue, give it back:

``` r

reply |> chat_complete("Which datasets were used?")
```

Check the answers against the pages. For this second question, the model
also named datasets that are not in the four pages it was given.

For a long reply, `stream = TRUE` prints the text as it is written.

### Extract data that can be checked

With a [JSON schema](https://json-schema.org), the reply is data. Ask
for the exact sentence with each value:

``` r

schema <- r"({
  "type": "object",
  "properties": {
    "datasets": {
      "type": "array",
      "items": {
        "type": "object",
        "properties": {
          "name": {"type": "string"},
          "page": {"type": "integer"},
          "quote": {"type": "string", "description": "The exact sentence"}
        },
        "required": ["name", "page", "quote"],
        "additionalProperties": false
      }
    }
  },
  "required": ["datasets"],
  "additionalProperties": false
})"

reply <- doc |> chat_complete("Which datasets were used?", schema = schema)
datasets <- chat_data(reply)$datasets
```

Then look for each sentence in the document, to trace the value to its
page:

``` r

find_page <- function(quote) {
  pages$page[grepl(quote, pages$markdown, fixed = TRUE)][1]
}
datasets$found_on <- vapply(datasets$quote, find_page, 1L)

datasets[c("name", "page", "found_on")]
#> # A tibble: 8 × 3
#>   name         page found_on
#>   <chr>       <int>    <int>
#> 1 WILDS           1        1
#> 2 ImageNet        1        1
#> 3 BREEDS          1        1
#> 4 CIFAR           1        1
#> 5 MNIST           1        1
#> 6 ImageNet-C      2        3
#> 7 ImageNet-v2     2        3
#> 8 ImageNet-R      2        3
```

All the sentences are in the document, but the model gave the wrong page
for the last three. A sentence that is not in the document would have
`NA`.

### Let the model call R functions

With
[`tool_function()`](https://tada.science/gagnant/reference/chat_tools.md),
a model can ask for an R function to be called. It only asks: you see
the call, and decide whether to run it. The types of the arguments come
from the function, so you only describe what they mean:

``` r

get_forecast <- function(city, days = 3L, unit = c("celsius", "fahrenheit")) {
  # ...
}

forecast <- tool_function(
  get_forecast, "Weather forecast for a city",
  parameters = list(city = "A city, such as Lyon", days = "From 1 to 7", unit = "Unit")
)
```

When the function does not tell the type of an argument, use the fields
of a JSON schema for it, such as
`list(type = "number", description = "In euros")`. A complete JSON
schema works too. An
[article](https://tada.science/gagnant/articles/tools.html) has
examples.

[`tool_ocr()`](https://tada.science/gagnant/reference/tool_ocr.md) is
such a tool, for a model to read the documents of a folder:

``` r

reports <- tool_ocr("reports")

reply <- chat_complete("Which report mentions Lyon?", tools = reports)
chat_tool_calls(reply)

reply |> chat_tool_results(reports) |> chat_complete(tools = reports)
```

### Let Mistral keep the conversation

With
[`conversation_start()`](https://tada.science/gagnant/reference/conversations.md),
the history stays at Mistral, and each call only sends what is new.
Mistral says that this part of its API is about to be deprecated: for
code that has to last, use
[`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md).

``` r

conv <- conversation_start("Suggest a name for a sailing club in Marseille.")
conv <- conversation_append(conv, "Something shorter?")

conversation_history(conv)
conversation_delete(conv)
```

### Let Mistral search the documents

A library is a set of documents that Mistral stores and searches during
a conversation. As this depends on conversations, it may stop working
too: [`tool_ocr()`](https://tada.science/gagnant/reference/tool_ocr.md)
does not have this problem.

``` r

lib <- library_create("Annual reports")
library_upload(lib, "reports")
library_wait(lib)

conv <- conversation_start("Compare revenue across years", library = lib)
chat_text(conv)
chat_sources(conv)

library_delete(lib)
```

### Transcribe a recording

``` r

interview <- transcribe("interview.mp3", diarize = TRUE)
transcription_text(interview)
transcription_segments(interview)
```

The segments are a tibble that says who spoke, and when.

The other way round,
[`speak()`](https://tada.science/gagnant/reference/speak.md) reads a
text aloud.
[`voices()`](https://tada.science/gagnant/reference/speak.md) lists the
voices.

``` r

speak("Your order shipped this morning.", "order.mp3", voice = "gb_jane_neutral")
```

### Send many requests for half the price

A batch is processed when Mistral has time, usually within minutes. R
does not have to stay open.

``` r

job <- batch_ocr("reports")
batch_wait(job)
batch_results(job)
batch_delete(job)
```

### Search in many documents

A search index finds passages by meaning and by words, with their page.
It does not need a conversation.

``` r

index <- index_create("reports")
index_add(index, lapply(list.files("reports", full.names = TRUE), ocr))
index_search(index, "How did revenue change?")
index_delete(index)
```

### Run workflows

Start a workflow that is already deployed at Mistral, or run it on a
schedule.

``` r

execution <- workflow_start("monthly-report", input = list(month = "2026-12"))
execution_get(execution)$status
```

### Search by meaning

[`embeddings()`](https://tada.science/gagnant/reference/embeddings.md)
turns texts into a matrix of numbers, with one row per text. Texts with
a similar meaning have similar rows.

``` r

x <- embeddings(c("The cat sleeps", "A feline is napping", "Revenue went up"))
```

### Good to know

A local file is uploaded to Mistral, then deleted from their servers
once it has been processed, unless you ask to keep it.

## gagnant and ellmer

[ellmer](https://ellmer.tidyverse.org) is for chatting with models from
many providers, Mistral included. gagnant is for what Mistral offers,
documents first.

- **Use gagnant** to read documents, transcribe, speak, compute
  embeddings, moderate, send batches to Mistral, or work with its files,
  libraries and search indexes.
- **Use ellmer** to chat with several providers, or for a chat that runs
  tools by itself, chats in parallel, or has a window to type in.

gagnant can chat too, which is enough when you only use Mistral, or want
to see each tool call before it runs.

They work together: gagnant reads the document, and ellmer chats about
it, with any provider.

``` r

doc <- gagnant::ocr("report.pdf")

chat <- ellmer::chat_anthropic()
chat$chat("What are the main findings?", gagnant::ocr_markdown(doc, page_markers = TRUE))
```

[`tool_ocr()`](https://tada.science/gagnant/reference/tool_ocr.md) can
also be a tool of an ellmer chat: see
[`?tool_ocr`](https://tada.science/gagnant/reference/tool_ocr.md).
