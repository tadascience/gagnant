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
  reply <- chat_complete("Capital of France?", model = "m", max_tokens = 10, options = list(top_p = 0.5))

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

test_that("the prompt can come before or after its context", {
  log <- local_api(json(chat_body()), json(chat_body()), json(chat_body()), json(chat_body()))
  chat_complete("Findings?", ocr_result())
  reply <- ocr_result() |> chat_complete("Findings?")
  expect_equal(body_of(log, 1), body_of(log, 2))

  chat_complete("More?", reply)
  reply |> chat_complete("More?")
  expect_equal(body_of(log, 3), body_of(log, 4))
  expect_equal(body_of(log, 4)$messages[[3]], list(role = "user", content = "More?"))
})

test_that("a URL is a document, unless it is named", {
  log <- local_api(json(chat_body()))
  chat_complete(prompt = "https://example.com", "https://example.com/a.pdf")
  content <- body_of(log)$messages[[1]]$content
  expect_equal(content[[1]]$document_url, "https://example.com/a.pdf")
  expect_equal(content[[2]]$text, "https://example.com")
})

test_that("the prompt is sent last, after the context in its order", {
  log <- local_api(json(chat_body()), json(chat_body()))
  api <- list(role = "user", content = "c")
  chat_complete("now", user = "a", assistant = "b", api, system = "s")
  chat_complete(!!!list(user = "a", assistant = "b", "now"), list(api), system = "s")

  messages <- body_of(log)$messages
  expect_equal(vapply(messages, `[[`, "", "role"), c("system", "user", "assistant", "user", "user"))
  expect_equal(vapply(messages, `[[`, "", "content"), c("s", "a", "b", "c", "now"))
  expect_equal(body_of(log, 2)$messages, messages)
})

test_that("system replaces the instructions of a previous reply", {
  log <- local_api(json(chat_body()), json(chat_body()), json(chat_body()))
  first <- chat_complete("a", system = "old")
  chat_complete("b", first)
  chat_complete("b", first, system = "new")
  systems <- function(i) Filter(function(m) m$role == "system", body_of(log, i)$messages)
  expect_equal(systems(2), list(list(role = "system", content = "old")))
  expect_equal(systems(3), list(list(role = "system", content = "new")))
})

test_that("a reply can be continued, and keeps what the API returned", {
  chunks <- list(list(type = "thinking", thinking = list()), list(type = "text", text = "Paris"))
  log <- local_api(json(chat_body(chunks)), json(chat_body("Rome")), json(chat_body("Madrid")))
  first <- chat_complete("France?")
  second <- chat_complete("Italy?", first)
  chat_complete("Spain?", second)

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
  expect_length(chat_history(reply), 3)

  two <- chat_body()
  two$choices <- c(two$choices, chat_body("Lyon")$choices)
  two <- resp_chat(json(two))
  expect_equal(chat_text(two), c("Paris", "Lyon"))
  expect_error(chat_complete("a", two), "2 replies")

  call <- list(id = "a", `function` = list(name = "f", arguments = "{\"x\":1}"))
  tool <- resp_chat(json(chat_body(NULL, tool_calls = list(call))))
  expect_output(print(tool), "asks for f {\"x\":1}", fixed = TRUE)
})

test_that("a reply that was cut is shown as incomplete", {
  body <- chat_body("Par")
  body$choices[[1]]$finish_reason <- "length"
  expect_output(print(resp_chat(json(body))), "incomplete: length")
})

test_that("documents are sent with the prompt", {
  log <- local_api(json(chat_body()), json(chat_body()), json(chat_body()))
  reply <- chat_complete("Findings?", ocr_result())
  content <- body_of(log)$messages[[1]]$content
  expect_match(content[[1]]$text, "<document source=\"a.pdf\">\n<page number=\"1\">", fixed = TRUE)
  expect_equal(content[[2]], list(type = "text", text = "Findings?"))

  # continuing sends the document once, where it was
  chat_complete("More?", reply)
  messages <- body_of(log, 2)$messages
  expect_equal(messages[[1]]$content, content)
  expect_equal(messages[[3]], list(role = "user", content = "More?"))

  chat_complete("Compare", new_file(file_body("f")), list("https://example.com/a.pdf", "https://example.com/a.png"), ocr_result())
  types <- vapply(body_of(log, 3)$messages[[1]]$content, `[[`, "", "type")
  expect_equal(types, c("file", "document_url", "image_url", "text", "text"))
})

test_that("mistakes are found before anything is sent", {
  local_api()
  path <- local_pdf()
  expect_error(chat_complete(), "no prompt")
  expect_error(chat_complete(1), "no prompt")
  expect_error(chat_complete(c("a", "b")), "no prompt")
  expect_error(chat_complete(ocr_result()), "no prompt")
  expect_error(chat_complete("https://example.com"), "no prompt")
  expect_error(chat_complete(""), "single string")
  expect_error(chat_complete(prompt = 1), "single string")
  expect_error(chat_complete("a", "b"), "one prompt, not 2.*Name earlier messages")
  expect_error(chat_complete("a", list("b")), "In a list, name messages")
  expect_error(chat_complete("a", path), "ocr(", fixed = TRUE)
  expect_error(chat_complete("a", 1), "context of a prompt")
  expect_error(chat_complete("a", user = 1), "single string")
  expect_error(chat_complete("a", temprature = 1), "Unknown argument .*temprature")
  expect_error(chat_complete("a", options = list(1)), "named list")
  expect_error(chat_complete("a", options = list(model = "m")), "use the arguments")
  expect_error(chat_complete("a", options = list(stream = TRUE)), "use the arguments")
  expect_error(chat_complete("a", stream = "yes"), "stream")
  expect_error(chat_complete("a", stream = TRUE, options = list(n = 2)), "one reply")
  expect_error(chat_text("a"), "must be a result of")
})

test_that("API errors are reported", {
  local_api(json(list(object = "error", message = "Invalid model: nope"), 400))
  expect_error(chat_complete("a", model = "nope"), "Invalid model", class = "gagnant_error_http_400")
})
