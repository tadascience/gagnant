# gagnant

Unofficial R client for the Mistral AI API.

## Commands

``` sh
Rscript -e 'devtools::document()'      # after editing roxygen comments
Rscript -e 'devtools::test()'          # offline, no key needed
Rscript -e 'devtools::check()'         # no errors or warnings, explain any note
Rscript -e 'devtools::build_readme()'  # after editing README.Rmd
Rscript data-raw/update-openapi.R      # refresh the pinned API spec
```

## Conventions

Read `CONTRIBUTING.md` before adding an endpoint.

- `data-raw/openapi.yaml` is the reference for endpoints, fields and
  defaults. It is large: search it rather than reading it whole. Never
  edit it by hand.
- Tests run offline, without a key, with mocked responses. They cover
  success and API errors.
- Never call the real API from tests, examples or CI: it costs money and
  uploads files. `data-raw/live-api.R` is the only script that does. Ask
  before calling it at all.
- The key never appears in printed requests, errors, logs or test
  fixtures.
- Few dependencies: httr2 for HTTP. The package does not depend on
  ellmer: results are plain R objects that work in any chat.
- Functions have no `mistral_` prefix: they should read well as
  [`gagnant::ocr()`](https://tada.science/gagnant/reference/ocr.md).
- API objects are plain lists with a light S3 class, and listings are
  tibbles. Keep fields that the package does not know.
- Functions that consume `...` collect it with `rlang::list2(...)`.
- Every exported function is documented, with an example that does not
  run without a key.
- The README and `DESCRIPTION` say that the package is unofficial.
