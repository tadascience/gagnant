# Ask questions across a set of documents

There are three ways to ask Mistral about your documents with gagnant:

- **OCR as context:** read all the documents, and send all their text
  with the question.
- **[`tool_ocr()`](https://tada.science/gagnant/reference/tool_ocr.md):**
  let the model choose which documents to read, from a folder on your
  computer.
- **A library:** let Mistral store the documents, and search them during
  a conversation.

This article asks the same questions in these three ways, and says when
to use each.

## The documents

They are four papers about penguins, 49 pages in total:

- [Gorman et al. (2014)](https://doi.org/10.1371/journal.pone.0090081),
  about the differences between males and females. Its data are in the
  palmerpenguins package.
- [Dunn et al. (2016)](https://doi.org/10.1371/journal.pone.0164025),
  about the number of penguins at Signy Island.
- [Polito et al. (2011)](https://doi.org/10.1371/journal.pone.0026642),
  about what penguins eat.
- [Sclater (1888)](https://archive.org/details/biostor-288220), about
  the emperor penguin. This one is a scan.

## The questions

1.  **One document has the answer.** What was the weight of the heaviest
    emperor penguin that the people of the ship Terror killed? It is 78
    pounds, in the scan, in a sentence that starts on one page and ends
    on the next.
2.  **The answer is in several documents.** Which species declined the
    most at Signy Island? What do the other papers say about its males
    and females, and about its diet compared to the gentoo penguin?
3.  **No document has the answer.** What was the mean weight of the
    emperor penguins at Signy Island in 2015/16?

Each answer had to follow a schema, with `found`, `answer`, and exact
`quotes` with their document and page.

## Three ways to ask

### OCR as context

``` r

library(gagnant)

files <- list.files("penguins", full.names = TRUE)
docs <- lapply(files, ocr)
reply <- chat_complete(!!!docs, question, schema = schema)
chat_data(reply)
```

### `tool_ocr()`

``` r

reader <- tool_ocr("penguins")

reply <- chat_complete(question, tools = reader)
while (nrow(chat_tool_calls(reply)) > 0) {
  results <- chat_tool_results(reply, reader)
  reply <- chat_complete(results, tools = reader)
}
chat_text(reply)
```

### A library

``` r

lib <- library_create("Penguins")
library_upload(lib, "penguins")
library_wait(lib)

conv <- conversation_start(question, library = lib)
chat_text(conv)

library_delete(lib)
```

Libraries need conversations, and Mistral says that these are about to
be deprecated.

## What came back

Each question was asked once in each way, on 23 December 2026, with
`mistral-small-latest`. This is an example, not a benchmark: another run
can give other results.

|  | OCR as context | [`tool_ocr()`](https://tada.science/gagnant/reference/tool_ocr.md) | Library |
|----|----|----|----|
| **1. One document** | Right | Right | Right, but repeated |
| **2. Several documents** | Right | Right, but repeated | Right |
| **3. No answer** | Says so | Says so, but repeated | Says so, but repeated |

All the answers were right, and nothing was made up for the third
question. What differs is the number of tokens, and whether the answer
could be used as data.

| Tokens | OCR as context | [`tool_ocr()`](https://tada.science/gagnant/reference/tool_ocr.md) | Library |
|----|----|----|----|
| **1. One document** | 60,340 | 5,933 | 101,712 |
| **2. Several documents** | 60,781 | 61,084 | 14,847 |
| **3. No answer** | 60,304 | 22,189 | 119,048 |

- **OCR as context** always sends everything. OCR took 22 seconds, once,
  and then each answer took less than 4 seconds.
- **[`tool_ocr()`](https://tada.science/gagnant/reference/tool_ocr.md)**
  only reads what it needs. For the first question, it listed the
  folder, then opened only the scan: 10 pages of OCR rather than 49.
- **The library** used the most tokens when the answer was repeated, and
  the fewest for the second question.

OCR costs [\$4 for 1,000 pages](https://mistral.ai/pricing), so 20 cents
for the 49 pages. Asking a question about all of them costs about 1 cent
more.

## Two things to know

### Ask for the data without the tools

Four of the six answers with
[`tool_ocr()`](https://tada.science/gagnant/reference/tool_ocr.md) or
the library could not be read by
[`chat_data()`](https://tada.science/gagnant/reference/chat_results.md):
the model gave the right answer, then gave it again and again. This
happened when the request had both a schema and tools.

The solution is to let the tools run, and then to give their results to
the model again, with the schema but without the tools:

``` r

answer <- chat_complete(results, schema = schema)
chat_data(answer)
```

We tried this with the results of
[`tool_ocr()`](https://tada.science/gagnant/reference/tool_ocr.md) for
questions 2 and 3. Both gave one answer that could be read.

### Look for the quotes yourself

The model was asked to copy exact quotes. Some are not exact. This one
is given between quotation marks, with a page number:

> Chinstrap penguins declined by 68% (-3.6% per annum) in pair numbers
> over the 32 year period between 1978/79 and 2009/10.

The numbers are right, but the paper has no such sentence. It says:

> Overall the all-island population has experienced a 67.7% decline
> (-3.6% per annum) in pair numbers over the 32 year period between
> 1978/79 and 2009/10.

The page numbers were often wrong too. So look for each quote in the
text, and get its page from there:

``` r

simplify <- function(x) gsub("[^[:alnum:]]", "", tolower(x))

pages <- ocr_pages(docs[[1]])
found <- grepl(simplify(quote), simplify(pages$markdown), fixed = TRUE)
pages$page[found]
```

A quote that is not found is not always wrong. The sentence with the 78
pounds is exact, but it is not found, because a footnote and the header
of the next page are in the middle. These are the quotes to check by
eye.

## Which one to use

- **A few documents, or many questions about the same ones:** OCR as
  context. It is the simplest, and the only one that gave an answer that
  could be read every time. The documents must fit in the context of the
  model.
- **A folder with many documents, when each question needs a few of
  them:**
  [`tool_ocr()`](https://tada.science/gagnant/reference/tool_ocr.md).
  The files stay on your computer until the model asks for them.
- **More documents than the model can read at once:** a library can
  search them, but Mistral keeps them until you delete them, and
  conversations are about to be deprecated. For something that has to
  last, use a [search
  index](https://tada.science/gagnant/reference/search_index.md)
  instead: it does not need a conversation, but Mistral keeps the text
  too.

The
[script](https://github.com/tadascience/gagnant/blob/main/data-raw/article/ask-documents.R)
and all the
[answers](https://github.com/tadascience/gagnant/tree/main/data-raw/article)
are in the repository.
