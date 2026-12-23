# Contributing to gagnant

## Adding an endpoint

Check the path, fields and defaults in `data-raw/openapi.yaml`, then
write three functions, as in `R/files.R` and `R/ocr.R`:

1.  `req_thing()` builds the request, starting from `req_gagnant()`. It
    checks its inputs and sends nothing. Internal.
2.  `resp_thing()` turns a response into an R object. Internal.
3.  `thing()` is the exported function:
    `resp_thing(perform(req_thing()))`.

Keeping the steps apart lets tests look at a request without sending it,
and leaves room for parallel requests. Skip `resp_thing()` when there is
nothing to parse, as in
[`file_delete()`](https://mistral.tada.science/reference/files.md).

### Conventions

- **Requests** all go through `req_gagnant()` and `perform()`, which
  handle the key, the user agent, retries and errors. Use
  `repeatable = FALSE` for a request that creates something: it is then
  only sent again when it was refused for exceeding the rate limit.
- **Arguments** have the names and the defaults of the spec, unless
  there is a reason that the documentation gives. Optional ones are
  `NULL`, and are not sent.
- **JSON** turns R vectors of length 1 into single values. Use
  [`as.list()`](https://rdrr.io/r/base/list.html) for a field that must
  be an array, and read fields with `[[` when one name starts another,
  because `$` matches partial names.
- **Objects** are the parsed list, with a class such as `gagnant_file`.
  Do not drop the fields that the package does not know.
- **Listings** are tibbles, with a list-column that holds the objects.
- **Positions** count from 1 in arguments and tibbles, whatever the API
  does.
- **Errors** from the API have the classes
  `gagnant_error_http_<status>`, `gagnant_error_http` and
  `gagnant_error`. They never hold the request, whose headers have the
  key.
- **Preview endpoints** are marked experimental in their documentation.

### Generated functions

`R/generated-*.R` are written from the API spec. Never edit them. To add
or change a function, edit `data-raw/generator/overrides.yml`, then run:

``` sh
Rscript data-raw/generator/generate.R
Rscript -e 'devtools::document()'
```

The generator fails when the spec does not describe an argument, and for
what it cannot do, such as streaming, uploads, or a body that is one of
several objects. Write these functions by hand. What the generated
functions share is in `R/generated.R`.

### When the API changes

Every Monday, a job compares the pinned spec with the one that Mistral
publishes. When operations changed, it opens an issue that lists them,
or updates the open one. Then:

``` sh
Rscript data-raw/update-openapi.R
Rscript data-raw/generator/generate.R
Rscript -e 'devtools::document()'
Rscript data-raw/generator/coverage.R
```

### The coverage table

An article shows which parts of the API are covered. For a new
handwritten function, add its operations to
`data-raw/generator/coverage.yml`, then run
`Rscript data-raw/generator/coverage.R`.

### Streaming

`perform_stream()` replaces `perform()`: it calls a function with the
data of each event, and closes the connection whatever happens. The
exported function should return the same object with and without
streaming, as `stream_chat()` does. In the spec, a path that ends with
`#stream` is not a URL: the request goes to the path before the `#`.

## Tests

Tests run offline and without a key: `local_api()` in
`tests/testthat/helper-mock.R` answers the requests and records them.
Cover success and API errors.

`data-raw/live-api.R` checks the package against the real API. It costs
money and uploads files, so tests and CI never run it.
