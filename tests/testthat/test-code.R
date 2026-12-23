code_body <- list(
  id = "1", object = "chat.completion", model = "codestral-test",
  choices = list(list(index = 0, finish_reason = "stop", message = list(role = "assistant", content = "x + 1"))),
  usage = list(prompt_tokens = 8, completion_tokens = 3, total_tokens = 11)
)

test_that("code_complete() fills the gap", {
  log <- local_api(json(code_body), json(code_body))
  x <- code_complete("f <- function(x) ", "\nf(1)", stop = "\n", max_tokens = 10, options = list(random_seed = 1))
  expect_equal(sent(log), "POST /v1/fim/completions")
  expect_equal(log$requests[[1]]$body$data, list(
    model = "codestral-latest", prompt = "f <- function(x) ", suffix = "\nf(1)",
    max_tokens = 10, stop = list("\n"), random_seed = 1
  ))
  expect_equal(chat_text(x), "x + 1")
  expect_equal(chat_usage(x)$total_tokens, 11L)
  code_complete("x <- ")
  expect_equal(names(log$requests[[2]]$body$data), c("model", "prompt"))
})

test_that("code_complete() streams", {
  chunk <- function(text, end = NULL) list(model = "m", choices = list(list(index = 0, delta = list(content = text), finish_reason = end)))
  log <- local_stream(chunk("x +"), chunk(" 1", "stop"))
  expect_output(x <- code_complete("f", stream = TRUE), "x + 1", fixed = TRUE)
  expect_equal(chat_text(x), "x + 1")
  expect_true(log$req$body$data$stream)
})

test_that("code_complete() errors", {
  local_api(json(list(message = "Not a FIM model"), 400))
  expect_error(code_complete("f", model = "m"), "FIM", class = "gagnant_error_http_400")
  expect_error(code_complete(1), "prompt")
  expect_error(code_complete("f", stop = 1), "stop")
  expect_error(code_complete("f", options = list(suffix = "a")), "cannot set")
})
