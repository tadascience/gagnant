# Many documents for half the price

When you do not need the answers right now, send all the requests in a
batch. Mistral processes them when it has time, for [half the
price](https://docs.mistral.ai/inference/batch-processing). R does not
have to stay open.

This article reads a folder of papers, then asks a question about each
of them, in two batches. The results are the ones of 23 December 2026.

## Send the documents

[`batch_ocr()`](https://tada.science/gagnant/reference/batch.md) takes a
folder, or a vector of paths and URLs. Here there are four papers, and
an address that does not exist, to see what happens:

``` r

library(gagnant)

papers <- list.files("penguins", full.names = TRUE)
names(papers) <- tools::file_path_sans_ext(basename(papers))

job <- batch_ocr(c(papers, missing = "https://example.com/no-such-paper.pdf"))
job
#> <gagnant_batch> /v1/ocr
#> id:       5243a8dc-4b7d-4fa5-b97c-470c21873423
#> status:   QUEUED
#> requests: 0 of 0 done
```

The names are important: they say which result is which. Without them,
the names of the files are used.

## Come back later

Everything is at Mistral. You can wait:

``` r

batch_wait(job)
```

Or close R, and find the job another day:

``` r

batch_list()
job <- batch_get("5243a8dc-4b7d-4fa5-b97c-470c21873423")
```

This batch took one minute. It can be much longer: Mistral stops a job
after 24 hours, unless you change `timeout_hours`.

## Get the results

There is one row per request, in the same order. One that failed does
not stop the others: it has an `error`, and no `result`.

``` r

results <- batch_results(job)
results
#> # A tibble: 5 × 3
#>   id           result     error
#>   <chr>        <list>     <chr>
#> 1 dunn-2016    <ggnnt_cr> <NA>
#> 2 gorman-2014  <ggnnt_cr> <NA>
#> 3 polito-2011  <ggnnt_cr> <NA>
#> 4 sclater-1888 <ggnnt_cr> <NA>
#> 5 missing      <NULL>     File could not be fetched from url 'https://example.com/no-su…
```

The results are the same objects as from
[`ocr()`](https://tada.science/gagnant/reference/ocr.md). Save them,
then keep the ones that worked:

``` r

saveRDS(results, "ocr.rds")

ok <- is.na(results$error)
docs <- setNames(results$result[ok], results$id[ok])
```

To try the others again, once the problem is solved, send only these:
`batch_ocr(papers[failed])`, with their names in `failed`.

## Ask about each document

[`batch_chat()`](https://tada.science/gagnant/reference/batch.md) asks
many prompts. A prompt can be a list with its own document:

``` r

schema <- r"({
  "type": "object",
  "properties": {
    "title": {"type": "string"},
    "year": {"type": "integer", "description": "Year of publication"},
    "species": {"type": "array", "items": {"type": "string"}, "description": "Penguins that were studied, in lower case"},
    "finding": {"type": "string", "description": "The main finding, in at most 15 words"}
  },
  "required": ["title", "year", "species", "finding"],
  "additionalProperties": false
})"

prompts <- lapply(docs, function(doc) list(doc, "Describe this paper."))
job2 <- batch_chat(prompts, schema = schema)
batch_wait(job2)
answers <- batch_results(job2)
```

Then make a table from the answers:

``` r

data <- lapply(answers$result, chat_data)
tibble::tibble(
  document = answers$id,
  year = vapply(data, function(x) x$year, 1L),
  species = lapply(data, function(x) x$species),
  finding = vapply(data, function(x) x$finding, "")
)
```

| document | year | species | finding |
|----|----|----|----|
| dunn-2016 | 2016 | adélie, chinstrap, gentoo | Adélie and chinstrap penguins declined while gentoo penguins increased over 38 years |
| gorman-2014 | 2014 | adélie, chinstrap, gentoo | Sex-specific foraging niche in chinstrap and gentoo penguins linked to size dimorphism |
| polito-2011 | 2011 | chinstrap, gentoo | Stable isotope analysis better detects inter-annual and species-specific diet differences than stomach content \[…\] |
| sclater-1888 | 1888 | emperor | Provided detailed anatomical and historical review of Emperor Penguin |

If a request can fail, or an answer can be cut, look at `answers$error`
first. To check what the model wrote, see [From a pile of PDFs to a data
frame](https://tada.science/gagnant/articles/extract.md).

## Clean up

The documents, the requests and the results stay at Mistral until you
delete them:

``` r

batch_delete(job)
batch_delete(job2)
```

## When to use a batch

- **Many requests that can wait:** the OCR of an archive, or the same
  question about each document.
- **Not for a chat, nor for tools:** each request is alone, and nobody
  is there to run the tools.
- **Try a few requests first,** with
  [`ocr()`](https://tada.science/gagnant/reference/ocr.md) and
  [`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md).
  A mistake in the schema is cheaper to find on one document than on a
  thousand.
- **[`batch_create()`](https://tada.science/gagnant/reference/batch.md)**
  is for the other endpoints, such as embeddings and moderation.
