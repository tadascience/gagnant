chat_body <- function(content = "Paris", ...) {
  list(
    id = "1", model = "m-1", new_field = "kept",
    choices = list(list(
      index = 0, finish_reason = "stop",
      message = list(role = "assistant", content = content, ...)
    )),
    usage = list(prompt_tokens = 5, completion_tokens = 2, total_tokens = 7)
  )
}
body_of <- function(log, i = 1) log$requests[[i]]$body$data

test_that("chat_complete() sends a string, and returns the reply", {
  log <- local_api(json(chat_body()))
  reply <- chat_complete("Capital of France?", model = "m", max_tokens = 10, top_p = 0.5)

  expect_equal(sent(log), "POST /v1/chat/completions")
  expect_equal(body_of(log), list(
    model = "m",
    messages = list(list(role = "user", content = "Capital of France?")),
    max_tokens = 10, top_p = 0.5
  ))
  expect_s3_class(reply, "gagnant_chat")
  expect_equal(reply$new_field, "kept")
  expect_equal(chat_text(reply), "Paris")
  expect_equal(chat_usage(reply)$total_tokens, 7L)
  expect_equal(capture.output(print(reply)), c("<gagnant_chat> m-1, 7 tokens", "Paris"))
})

test_that("messages can be named strings, API messages, or a mix", {
  user <- list(role = "user", content = "b")
  expect_equal(as_messages(list(system = "a", "b")), list(list(role = "system", content = "a"), user))
  expect_equal(as_messages(c(system = "a", user = "b")), list(list(role = "system", content = "a"), user))
  expect_equal(as_messages(user), list(user))
  expect_equal(as_messages(list(user, "b")), list(user, user))
})

test_that("a reply can be continued, and keeps what the API returned", {
  chunks <- list(list(type = "thinking", thinking = list()), list(type = "text", text = "Paris"))
  log <- local_api(json(chat_body(chunks)), json(chat_body("Rome")), json(chat_body("Madrid")))
  first <- chat_complete("France?")
  second <- chat_complete(list(first, "Italy?"))
  chat_complete(list(second, "Spain?"))

  expect_equal(
    vapply(body_of(log, 3)$messages, `[[`, "", "role"),
    c("user", "assistant", "user", "assistant", "user")
  )
  expect_equal(body_of(log, 2)$messages[[2]]$content, chunks)
})

test_that("replies made of chunks are read", {
  read <- function(content) chat_text(resp_chat(json(chat_body(content))))
  expect_equal(read(list(
    list(type = "thinking", thinking = list(list(type = "text", text = "Hmm"))),
    list(type = "text", text = "The capital "),
    list(type = "text", text = "is Paris"),
    list(type = "reference", reference_ids = list(1))
  )), "The capital is Paris")
  expect_equal(read(NULL), "")
})

test_that("several messages, several replies and tool calls are handled", {
  body <- chat_body()
  body$choices[[1]]$message <- NULL
  body$choices[[1]]$messages <- list(
    list(role = "assistant", tool_calls = list(list(id = "a"))),
    list(role = "tool", content = "raw"),
    list(role = "assistant", content = "Done")
  )
  reply <- resp_chat(json(body))
  expect_equal(chat_text(reply), "Done")
  expect_length(as_messages(reply), 3)

  two <- chat_body()
  two$choices <- c(two$choices, chat_body("Lyon")$choices)
  two <- resp_chat(json(two))
  expect_equal(chat_text(two), c("Paris", "Lyon"))
  expect_error(as_messages(two), "2 replies")

  tool <- resp_chat(json(chat_body(NULL, tool_calls = list(list(id = "a")))))
  expect_output(print(tool), "1 tool call")
})

test_that("a reply that was cut is shown as incomplete", {
  body <- chat_body("Par")
  body$choices[[1]]$finish_reason <- "length"
  expect_output(print(resp_chat(json(body))), "incomplete: length")
})

test_that("documents are added to the last message", {
  log <- local_api(json(chat_body()), json(chat_body()))
  chat_complete(list(system = "s", user = "Findings?"), documents = ocr_result())
  content <- body_of(log)$messages[[2]]$content
  expect_match(content[[1]]$text, "<document source=\"a.pdf\">\n<page number=\"1\">", fixed = TRUE)
  expect_equal(content[[2]], list(type = "text", text = "Findings?"))

  chat_complete("Compare", documents = list(
    new_file(file_body("f")), "https://example.com/a.pdf", "https://example.com/a.png", ocr_result()
  ))
  types <- vapply(body_of(log, 2)$messages[[1]]$content, `[[`, "", "type")
  expect_equal(types, c("file", "document_url", "image_url", "text", "text"))
  expect_length(add_documents(as_messages("a"), "https://example.com/a.pdf")[[1]]$content, 2)
})

test_that("mistakes are found before anything is sent", {
  local_api()
  expect_error(chat_complete(1), "must be a string or a list")
  expect_error(chat_complete(list()), "must be a string or a list")
  expect_error(chat_complete(list(robot = "a")), "role")
  expect_error(chat_complete(list(user = c("a", "b"))), "single string")
  expect_error(chat_complete("a", "b"), "must be named")
  expect_error(chat_complete("a", stream = TRUE), "streaming")
  expect_error(chat_complete("a", documents = "report.pdf"), "ocr(\"report.pdf\")", fixed = TRUE)
  expect_error(chat_complete(c(assistant = "a"), documents = ocr_result()), "from the user")
  expect_error(chat_text("a"), "must be a result of")
})

test_that("API errors are reported", {
  local_api(json(list(object = "error", message = "Invalid model: nope"), 400))
  expect_error(chat_complete("a", model = "nope"), "Invalid model", class = "gagnant_error_http_400")
})
