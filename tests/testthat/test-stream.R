# httr2 cannot mock a stream: replace the functions that use the connection.
local_stream <- function(..., done = TRUE, env = parent.frame()) {
  events <- lapply(list(...), function(x) {
    if (is_condition(x)) x else list(data = as.character(jsonlite::toJSON(x, auto_unbox = TRUE, null = "null")))
  })
  if (done) events <- c(events, list(list(data = "[DONE]")))
  log <- new.env()
  log$closed <- 0

  withr::local_envvar(MISTRAL_API_KEY = "not-a-real-key", .local_envir = env)
  local_mocked_bindings(
    open_stream = function(req, ...) {
      log$req <- req
      structure(list(), class = "fake_stream")
    },
    next_event = function(resp, ...) {
      if (length(events) == 0) return(NULL)
      event <- events[[1]]
      events <<- events[-1]
      if (is_condition(event)) stop(event)
      event
    },
    .env = env
  )
  registerS3method("close", "fake_stream", function(con, ...) log$closed <- log$closed + 1, envir = baseenv())
  log
}

chunk <- function(delta = list(), finish_reason = NULL, ...) {
  list(
    id = "1", object = "chat.completion.chunk", model = "m-1",
    choices = list(list(index = 0, delta = delta, finish_reason = finish_reason)), ...
  )
}
usage <- list(prompt_tokens = 5, completion_tokens = 2, total_tokens = 7)

test_that("stream = TRUE prints the text, and returns the whole reply", {
  log <- local_stream(
    chunk(list(role = "assistant", content = "")),
    chunk(list(content = "The capital ")),
    chunk(list(content = "is Paris")),
    chunk(list(content = ""), "stop", usage = usage)
  )
  expect_output(reply <- withVisible(chat_complete("France?", stream = TRUE)), "^The capital is Paris$")
  expect_false(reply$visible)
  reply <- reply$value

  expect_true(log$req$body$data$stream)
  expect_equal(log$closed, 1)
  expect_s3_class(reply, "gagnant_chat")
  expect_equal(reply$choices, list(list(
    index = 0L, finish_reason = "stop",
    message = list(role = "assistant", content = "The capital is Paris")
  )))
  expect_equal(chat_usage(reply)$total_tokens, 7L)
  expect_length(chat_history(reply), 2)
})

test_that("stream can be a function", {
  local_stream(chunk(list(content = "a")), chunk(list(content = "b"), "stop"))
  pieces <- character()
  expect_silent(reply <- chat_complete("x", stream = function(text) pieces <<- c(pieces, text)))
  expect_equal(pieces, c("a", "b"))
  expect_equal(chat_text(reply), "ab")
})

test_that("reasoning and text are put back together", {
  thinking <- function(text) list(type = "thinking", thinking = list(list(type = "text", text = text)))
  local_stream(
    chunk(list(content = list(thinking("Hm")))),
    chunk(list(content = list(thinking("m")))),
    chunk(list(content = list(list(type = "text", text = "Par")))),
    chunk(list(content = "is")),
    chunk(list(content = list(list(type = "reference", reference_ids = list(1)))), "stop")
  )
  expect_output(reply <- chat_complete("x", stream = TRUE), "^Paris$")
  expect_equal(reply$choices[[1]]$message$content, list(
    thinking("Hmm"),
    list(type = "text", text = "Paris"),
    list(type = "reference", reference_ids = list(1L))
  ))
})

test_that("tool calls are put back together", {
  call <- function(id, name, arguments, index = 0) {
    list(id = id, index = index, `function` = list(name = name, arguments = arguments))
  }
  local_stream(
    chunk(list(tool_calls = list(call("a", "f", "{\"x\":")))),
    chunk(list(tool_calls = list(call("null", "", "1}")))),
    chunk(list(tool_calls = list(call("b", "g", "{}"), call("c", "h", "{}", 1))), "tool_calls")
  )
  reply <- chat_complete("x", stream = identity)
  calls <- reply$choices[[1]]$message$tool_calls
  expect_equal(vapply(calls, `[[`, "", "id"), c("a", "b", "c"))
  expect_equal(calls[[1]][["function"]], list(name = "f", arguments = "{\"x\":1}"))
})

test_that("several messages in a reply are kept apart", {
  local_stream(
    chunk(list(index = 0, role = "assistant", content = "Let me look. ")),
    chunk(list(index = 1, role = "tool", content = "raw")),
    chunk(list(index = 2, role = "assistant", content = "Done"), "stop")
  )
  expect_output(reply <- chat_complete("x", stream = TRUE), "^Let me look. Done$")
  expect_length(reply$choices[[1]]$messages, 3)
  expect_equal(chat_text(reply), "Let me look. Done")
})

test_that("an error during the reply is reported, and the connection closed", {
  log <- local_stream(chunk(list(content = "Par")), list(object = "error", message = "Overloaded"))
  expect_output(
    expect_error(chat_complete("x", stream = TRUE), "Overloaded", class = "gagnant_error_stream"),
    "Par"
  )
  expect_equal(log$closed, 1)

  log <- local_stream(chunk(list(content = "Par")))
  expect_error(chat_complete("x", stream = function(text) stop("mine")), "mine")
  expect_equal(log$closed, 1)
})

test_that("an interrupt closes the connection", {
  interrupt <- structure(class = c("interrupt", "condition"), list(message = "", call = NULL))
  log <- local_stream(chunk(list(content = "Par")), interrupt)
  out <- tryCatch(chat_complete("x", stream = identity), interrupt = function(cnd) "interrupted")
  expect_equal(out, "interrupted")
  expect_equal(log$closed, 1)
})

test_that("a stream that ends too early is a warning", {
  local_stream(chunk(list(content = "Par")), done = FALSE)
  expect_warning(reply <- chat_complete("x", stream = identity), class = "gagnant_warning_incomplete")
  expect_equal(chat_text(reply), "Par")
})

test_that("an HTTP error is the same as without streaming", {
  local_api(json(list(object = "error", message = "Invalid model: nope"), 400))
  expect_error(
    chat_complete("a", stream = identity),
    "Invalid model", class = "gagnant_error_http_400"
  )
})

test_that("structured data can be streamed", {
  local_stream(chunk(list(content = '{"x":')), chunk(list(content = "[]}"), "stop"))
  schema <- r"({"type": "object", "properties": {"x": {"type": "array", "items": {"type": "string"}}}})"
  reply <- chat_complete("a", schema = schema, stream = identity)
  expect_identical(chat_data(reply), list(x = character()))
})
