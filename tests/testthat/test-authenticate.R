test_that("authenticate() asks for a key when there is none", {
  withr::local_envvar(MISTRAL_API_KEY = NA)
  expect_error(
    authenticate(httr2::request("https://example.com")),
    "MISTRAL_API_KEY"
  )
})

test_that("the key does not appear in a printed request", {
  withr::local_envvar(MISTRAL_API_KEY = "not-a-real-key")
  req <- authenticate(httr2::request("https://example.com"))

  printed <- capture.output(print(req), type = "output")
  expect_true(any(grepl("Authorization", printed)))
  expect_false(any(grepl("not-a-real-key", printed, fixed = TRUE)))
})
