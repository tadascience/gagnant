test_that("requests go to the region, and only there", {
  log <- local_api(json(list(data = list())), json(list(data = list(), total = 0)), region = "eu")
  models()
  file_list()
  urls <- vapply(log$requests, `[[`, "", "url")
  expect_true(all(startsWith(urls, "https://api.eu.mistral.ai/v1/")))

  log <- local_api(json(list(data = list())), region = "us")
  models()
  expect_equal(log$requests[[1]]$url, "https://api.us.mistral.ai/v1/models")
})

test_that("a mistake in the region sends nothing", {
  for (region in c("EU", "fr", "eu.example.com/")) {
    log <- local_api(region = region)
    expect_error(models(), "MISTRAL_REGION", class = "gagnant_error")
    expect_length(log$requests, 0)
  }
})

test_that("ocr() uploads nothing with a region", {
  log <- local_api(json(ocr_body()), region = "eu")
  doc <- ocr(local_pdf())
  expect_length(log$requests, 1)
  expect_equal(log$requests[[1]]$url, "https://api.eu.mistral.ai/v1/ocr")
  document <- log$requests[[1]]$body$data$document
  expect_equal(document$type, "document_url")
  expect_match(document$document_url, "^data:application/pdf;base64,[^\n]+$")
  expect_equal(attr(doc, "source"), document$document_name)

  log <- local_api(region = "eu")
  expect_error(ocr(local_pdf(), keep = TRUE), "not possible")
  expect_error(ocr("nope.pdf"), class = "gagnant_error_file_not_found")
  expect_length(log$requests, 0)
})

test_that("what a region does not have is a clear error", {
  missing <- json(list(message = "no Route matched with those values"), 404)
  local_api(missing, region = "eu")
  cnd <- expect_error(library_list(), "api.eu.mistral.ai", class = "gagnant_error_region")
  expect_s3_class(cnd, "gagnant_error_http_404")
  local_api(json(list(message = "Invalid model: mistral-embed"), 400), region = "us")
  expect_error(embeddings("a"), "models\\(\\)", class = "gagnant_error_http_400")

  local_api(missing)
  expect_error(library_list(), "no Route matched", class = "gagnant_error_http_404")
})
