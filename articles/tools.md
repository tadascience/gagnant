# Let a model call R functions

A model cannot run R code. With a tool, it can ask for one of your
functions to be called, and use the result in its answer. You see each
call before it runs.

``` r

library(gagnant)
```

The examples use a small table of sales. The answers of the model were
saved in December 2026, with the default model of
[`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md):
yours can be different.

``` r

sales <- data.frame(
  id = 1:5,
  city = c("Lyon", "Paris", "Lyon", "Nice", "Paris"),
  price = c(12, 80, 45.5, 20, 9),
  sold = c(TRUE, FALSE, TRUE, FALSE, TRUE)
)
```

## A first tool

[`tool_function()`](https://tada.science/gagnant/reference/chat_tools.md)
needs a function, and a description of what it does. The model chooses
from the description.

``` r

count_sales <- function(city = NULL, sold = TRUE) {
  x <- sales[sales$sold == sold, ]
  if (!is.null(city)) x <- x[x$city == city, ]
  nrow(x)
}

tool_function(count_sales, "Count the sales")
#> <gagnant_tool> count_sales(city, sold)
#> Count the sales
#> * city: string
#> * sold: boolean
```

The types of the arguments come from their default values. An argument
without a default is required.

## Describe the arguments

Say what the arguments mean, in words. The model can only use the
arguments that are in this list.

``` r

summarise_prices <- function(by = c("city", "sold"), digits = 1L) {
  by <- match.arg(by)
  aggregate(price ~ ., sales[c("price", by)], function(x) round(mean(x), digits))
}

prices <- tool_function(
  summarise_prices, "Average price of the sales, by group",
  parameters = list(by = "How to group the sales", digits = "Number of decimals")
)
prices
#> <gagnant_tool> summarise_prices(by, digits)
#> Average price of the sales, by group
#> * by: one of "city", "sold". How to group the sales
#> * digits: integer. Number of decimals
```

Several texts as a default, as for
[`match.arg()`](https://rdrr.io/r/base/match.arg.html), are the possible
values.

## Use the tool

Give the tool with the question. The model does not answer yet: it asks
for a call, and nothing has run.

``` r

reply <- chat_complete("What is the average price in each city? One line.", tools = prices)
chat_tool_calls(reply)$arguments[[1]]
#> $by
#> [1] "city"
#>
#> $digits
#> [1] 2
```

[`chat_tool_results()`](https://tada.science/gagnant/reference/chat_tools.md)
runs the function, and
[`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md)
sends the result to the model:

``` r

reply |>
  chat_tool_results(prices) |>
  chat_complete(tools = prices) |>
  chat_text()
#> Lyon: 28.75, Nice: 20.00, Paris: 44.50
```

The model can ask for more calls before it answers: repeat this until
[`chat_tool_calls()`](https://tada.science/gagnant/reference/chat_tools.md)
has no rows.

## Several values, and required numbers

A function does not say that an argument is a vector, nor that it is a
number when there is no default. For these arguments, use the fields of
a [JSON
schema](https://json-schema.org/understanding-json-schema/reference/type):

``` r

find_sales <- function(ids, max_price) {
  sales[sales$id %in% ids & sales$price <= max_price, ]
}

find <- tool_function(
  find_sales, "Find sales by number, up to a price",
  parameters = list(
    ids = list(type = "array", items = list(type = "integer"), description = "Numbers of the sales"),
    max_price = list(type = "number", description = "In euros")
  )
)
find
#> <gagnant_tool> find_sales(ids, max_price)
#> Find sales by number, up to a price
#> * ids: array of integer, required. Numbers of the sales
#> * max_price: number, required. In euros
```

``` r

reply <- chat_complete("Among sales 1, 2 and 3, which cost at most 50 euros? One line.", tools = find)
reply |>
  chat_tool_results(find) |>
  chat_complete(tools = find) |>
  chat_text()
#> Sales 1 and 3 cost at most 50 euros.
```

The function received `ids = 1:3`, which is an ordinary vector.

## A table

For anything else, write the complete JSON schema, as a string. It is
sent as it is. Here, the argument is an array of objects:

``` r

add_sales <- function(new) {
  print(new)
  "Added."
}

add <- tool_function(
  add_sales, "Add sales",
  parameters = r"({
    "type": "object",
    "required": ["new"],
    "properties": {
      "new": {
        "type": "array",
        "items": {
          "type": "object",
          "required": ["city", "price"],
          "properties": {"city": {"type": "string"}, "price": {"type": "number"}}
        }
      }
    }
  })"
)
```

The function receives a tibble:

``` r

reply <- chat_complete("Add a sale in Lille for 30 euros and one in Brest for 12.5.", tools = add)
results <- chat_tool_results(reply, add)
#> # A tibble: 2 × 2
#>   city  price
#>   <chr> <dbl>
#> 1 Lille  30
#> 2 Brest  12.5
```

## When the model is wrong

The arguments are checked before the function runs. If the model asked
for `find_sales()` with `ids = [1, "two"]`, the function would not run.
There would be a warning, and the model would receive this, to try
again:

    Error: `ids[2]` must be integer, not "two".

The same happens when the function fails: the model receives the message
of the error.

## Stay in control

- Look at
  [`chat_tool_calls()`](https://tada.science/gagnant/reference/chat_tools.md)
  before you run a tool that writes, sends or deletes. What the model
  has read can influence what it asks for.
- Types are checked, but not much else: check paths, limits and dates in
  the function. There are no dates in JSON, so they arrive as text.
- The results are sent to Mistral. See [where your data
  goes](https://tada.science/gagnant/articles/your-data.md).

[`tool_ocr()`](https://tada.science/gagnant/reference/tool_ocr.md) is a
tool that is ready to use, for a model to read the documents of a
folder: see [the article about
documents](https://tada.science/gagnant/articles/ask-documents.md). The
help of
[`tool_function()`](https://tada.science/gagnant/reference/chat_tools.md)
has all the details.
