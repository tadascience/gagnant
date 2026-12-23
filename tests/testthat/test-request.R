test_that("a missing key is a helpful error", {
  withr::local_envvar(MISTRAL_API_KEY = NA)
  expect_error(models(), "MISTRAL_API_KEY", class = "gagnant_error_no_key")
})

test_that("requests have a user agent, and path segments are escaped", {
  withr::local_envvar(MISTRAL_API_KEY = "not-a-real-key")
  req <- req_gagnant("v1", "files", "../models?a=b")
  expect_match(req$options$useragent, "^gagnant/[0-9.]+ ")
  expect_no_match(req$url, "../models", fixed = TRUE)
  expect_no_match(req$url, "?", fixed = TRUE)
})

test_that("only requests that are safe to repeat are repeated after a server error", {
  statuses <- c(429, 500, 502, 503, 504, 400, 401, 404, 422, 200)
  retried <- function(repeatable) {
    statuses[vapply(statuses, function(s) is_transient(httr2::response(s), repeatable), NA)]
  }
  expect_equal(retried(TRUE), c(429, 500, 502, 503, 504))
  expect_equal(retried(FALSE), 429)

  withr::local_envvar(MISTRAL_API_KEY = "not-a-real-key")
  upload <- req_file_upload(local_pdf())
  expect_false(upload$policies$retry_on_failure)
  expect_false(upload$policies$retry_is_transient(httr2::response(503)))
  expect_true(req_models()$policies$retry_is_transient(httr2::response(503)))
})

test_that("API errors have a class, the status and Mistral's message", {
  local_api(json(list(object = "error", message = "No {such} model"), 404))
  cnd <- expect_error(models(), "No {such} model", fixed = TRUE, class = "gagnant_error_http_404")
  expect_s3_class(cnd, "gagnant_error")
  expect_equal(cnd$status, 404)
  expect_equal(cnd$api_message, "No {such} model")
})

test_that("every shape of error message is understood", {
  message_of <- function(body) resp_error_message(json(body, 422))
  invalid <- list(list(loc = list("body", "pages", 0), msg = "Not an integer", type = "int"))

  expect_equal(message_of(list(detail = "Unauthorized")), "Unauthorized")
  expect_equal(message_of(list(detail = invalid)), "body.pages.0: Not an integer")
  expect_equal(message_of(list(message = list(detail = invalid))), "body.pages.0: Not an integer")
  expect_null(message_of(list(other = 1)))
  expect_null(resp_error_message(httr2::response(500)))
  expect_null(resp_error_message(httr2::response(502, body = charToRaw("<html>"))))
})

test_that("the key appears in no printed request, and no error", {
  key <- "s3cret-key-for-tests"
  local_api(json(list(message = paste("Bad key", key)), 401), key = key)

  req <- req_models()
  expect_false(any(grepl(key, capture.output(print(req)), fixed = TRUE)))
  expect_false(any(grepl(key, capture.output(str(req)), fixed = TRUE)))

  cnd <- expect_error(models(), class = "gagnant_error_http_401")
  shown <- c(conditionMessage(cnd), capture.output(print(cnd)), capture.output(str(unclass(cnd))))
  expect_false(any(grepl(key, shown, fixed = TRUE)))
  expect_match(conditionMessage(cnd), "Bad key <REDACTED>", fixed = TRUE)
})

test_that("models() gives one row per model", {
  local_api(json(list(object = "list", data = list(
    list(id = "m1", created = 1756746619, max_context_length = 32768, capabilities = list(ocr = TRUE)),
    list(id = "m2", name = "Two", capabilities = list())
  ))))
  out <- models()
  expect_equal(out$id, c("m1", "m2"))
  expect_equal(out$name, c(NA, "Two"))
  expect_equal(out$max_context_length, c(32768L, NA))
  expect_true(out$model[[1]]$capabilities$ocr)
})

test_that("a query does not change the escaping of an identifier", {
  local_api()
  req <- req_query(req_gagnant("v1", "files", "a/b?c#d"), x = c("1", "\u00e9&"), y = NULL)
  expect_equal(req$url, "https://api.mistral.ai/v1/files/a%2Fb%3Fc%23d?x=1&x=%C3%A9%26")
  expect_equal(req_query(req_gagnant("v1", "files", "a/b"))$url, "https://api.mistral.ai/v1/files/a%2Fb")
  expect_error(file_get(".."), "not an identifier")
})

test_that("functions with a query keep the identifier in one piece", {
  log <- local_api(json(list(url = "https://a.test")), json(list(data = list())), json(list(id = "p")))
  file_url("a/b")
  library_documents("a/b")
  prompt_get("a/b", version = 1)
  expect_match(sent(log), "/a%2Fb", all = TRUE)
})
