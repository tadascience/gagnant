# Find harmful or personal content

`moderate()` scores texts for categories such as violence, health
advice, or personal information (`"pii"`).

## Usage

``` r
moderate(x, ..., model = "mistral-moderation-2603")
```

## Arguments

- x:

  A character vector, or a reply from
  [`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md).
  For a reply, its last message is scored, given the rest of the chat.

- ...:

  These dots are for future extensions and must be empty.

- model:

  The model.

## Value

A tibble with one row per text and category, and the columns `id`,
`category`, `flagged` and `score`, from 0 to 1. `id` is the name of the
text, or its position.

## Details

The scores come from a model, which can be wrong. `flagged` is the
decision of Mistral: for a stricter or a looser one, compare `score` to
your own threshold.

## Examples

``` r
if (FALSE) { # \dontrun{
scores <- moderate(c(
  weather = "Such a lovely day today.",
  contact = "Call Ada Lovelace on 555 0199."
))
scores[scores$flagged, ]

moderate(chat_complete("How do I treat a cold?"))
} # }
```
