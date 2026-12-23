result <- function(pii) list(categories = list(violence = FALSE, pii = pii > 0.5), category_scores = list(violence = 0, pii = pii))

test_that("moderate() gives one row per text and category", {
  log <- local_api(json(list(results = list(result(0.1), result(0.9)))), json(list(results = list(result(0.1)))))
  out <- moderate(c(a = "Hi", b = "Call Ada"))
  expect_equal(out, tibble::tibble(
    id = c("a", "a", "b", "b"), category = c("violence", "pii", "violence", "pii"),
    flagged = c(FALSE, FALSE, FALSE, TRUE), score = c(0, 0.1, 0, 0.9)
  ))
  expect_equal(sent(log), "POST /v1/moderations")
  expect_equal(log$requests[[1]]$body$data, list(model = "mistral-moderation-2603", input = list("Hi", "Call Ada")))
  expect_equal(moderate("Hi")$id, c("1", "1"))
  expect_equal(log$requests[[2]]$body$data$input, list("Hi"))
})

test_that("moderate() scores a reply in its chat", {
  log <- local_api(json(list(results = list(result(0.1)))))
  reply <- new_chat(
    list(choices = list(list(index = 0, message = list(role = "assistant", content = "Hello")))),
    messages = list(list(role = "user", content = "Hi"))
  )
  expect_equal(nrow(moderate(reply)), 2)
  expect_equal(sent(log), "POST /v1/chat/moderations")
  expect_equal(vapply(log$requests[[1]]$body$data$input, `[[`, "", "role"), c("user", "assistant"))
})

test_that("moderate() errors", {
  local_api(json(list(message = "Bad model"), 400), json(list(results = list())))
  expect_error(moderate("a"), "Bad model", class = "gagnant_error_http_400")
  expect_error(moderate("a"), "0 results for 1 text", class = "gagnant_error")
  expect_error(moderate(NA_character_), "missing")
  expect_error(moderate(1), "character vector")
})
