# From a pile of PDFs to a data frame

A model can read documents and fill a table from them. Some of the
values will be wrong, and they look like the others. This article makes
such a table, with the sentence that each value comes from, then lets R
check it.

The documents are the four papers about penguins of [another
article](https://tada.science/gagnant/articles/ask-documents.md). One is
a scan from 1888. The results are the ones of 23 December 2026, with
`mistral-small-latest`: another run gives others.

## Read the documents

``` r

library(gagnant)

files <- list.files("penguins", full.names = TRUE)
docs <- lapply(files, ocr)
names(docs) <- tools::file_path_sans_ext(basename(files))
```

Save the result, for example with
[`saveRDS()`](https://rdrr.io/r/base/readRDS.html): OCR is what costs
the most, and it only has to be done once. For many documents, [a
batch](https://tada.science/gagnant/articles/batches.md) is half the
price.

## Ask for a table

A [JSON schema](https://json-schema.org) says which columns to fill. The
important one is `quote`: without it, there is nothing to check.

``` r

schema <- r"({
  "type": "object",
  "properties": {
    "results": {
      "type": "array",
      "items": {
        "type": "object",
        "properties": {
          "species": {"type": "string", "description": "Common name of the penguin, in lower case"},
          "measure": {"type": "string", "description": "What the number is, in a few words"},
          "value": {"type": "number"},
          "unit": {"type": "string"},
          "quote": {"type": "string", "description": "The exact sentence that has the number"}
        },
        "required": ["species", "measure", "value", "unit", "quote"],
        "additionalProperties": false
      }
    }
  },
  "required": ["results"],
  "additionalProperties": false
})"

question <- "What are the five most important numbers about penguins in this document? Give one result per number."
```

Ask the same question to each document, rather than one question about
all of them: the answers cannot mix the documents, and each one is
short.

``` r

extract <- function(doc) {
  reply <- chat_complete(doc, question, schema = schema)
  chat_data(reply)$results
}

tables <- lapply(docs, extract)
results <- do.call(rbind, tables)
results$document <- rep(names(tables), vapply(tables, nrow, 1L))
```

This took 11 seconds, for 20 rows. They all look right.

## Check the table

Two questions can be answered without a model. Is the quote in the
document, and on which page? Is the value in the quote?

``` r

# letters and digits only: OCR and models do not agree on spaces and symbols
simplify <- function(x) gsub("[^[:alnum:]]", "", tolower(x))

find_page <- function(document, quote) {
  pages <- ocr_pages(docs[[document]])
  pages$page[grepl(simplify(quote), simplify(pages$markdown), fixed = TRUE)][1]
}

has_value <- function(value, quote) {
  numbers <- regmatches(quote, gregexpr("[0-9][0-9,]*([.][0-9]+)?", quote))[[1]]
  abs(value) %in% as.numeric(gsub(",", "", numbers))
}

results$page <- mapply(find_page, results$document, results$quote)
results$in_quote <- mapply(has_value, results$value, results$quote)
```

Both checks pass for 8 of the 20 rows. These can be traced to a page:

| Document | Species | Measure | Value | Page |
|----|----|----|----|----|
| dunn-2016 | adélie penguin | total population change over 38 years | 42 % decline | 4 |
| dunn-2016 | chinstrap penguin | total population change over 32 years | 67.7 % decline | 4 |
| dunn-2016 | gentoo penguin | total population change over 38 years | 255 % increase | 6 |
| dunn-2016 | chinstrap penguin | annual rate of population change | -3.6 % per annum | 4 |
| gorman-2014 | chinstrap penguin | probability of correctly classifying sex | 94.44 percent | 6 |
| sclater-1888 | emperor penguin | length | 39 inches | 4 |
| sclater-1888 | emperor penguin | weight | 40 pounds | 4 |
| sclater-1888 | emperor penguin | total length of the skull | 7 inches | 8 |

## Look at the rest

``` r

results[is.na(results$page) | !results$in_quote, ]
```

A row that fails is not always wrong. It is one to read. We looked for
these 12 in the papers:

| Rows | What we found |
|----|----|
| 3 | **Not supported.** The model gave a sea ice area of 1,000,000 or 2,000,000 km² for two species. The text of the paper has no such number, which could at best be read on a figure, and its sentence was changed. |
| 1 | **Not supported.** A difference of 0.2 per mil between males and females, with a sentence that has no number and is not in the paper. |
| 5 | Right, but from tables. There is no sentence to copy, so the model wrote one. |
| 1 | Right, but the sentence was rewritten. |
| 1 | Right: “seventy-eight pounds” is in words, and a footnote cuts the sentence in two. |
| 1 | Incomplete: “from sixty to seventy-five pounds” became 60. |

The 8 rows that passed were right. So the checks found all the values
that had no support, and asked us to read 12 rows rather than 49 pages.

They do not find everything. A value can be in the quote and mean
something else, such as another year or another species. For data that
matter, read the quotes of the other rows too: it is much faster than
reading the papers.

## To get fewer rows to read

- **Ask for precise things.** “The five most important numbers” leaves
  the choice to the model, and it chose sea ice. “The number of breeding
  pairs, by species and year” does not.
- **Let it say that there is nothing.** Asking for five results is
  asking for five, whether they exist or not. An array can be empty, and
  a field can be `{"type": ["number", "null"]}`.
- **Say what to quote in a table:** the row, for example.
