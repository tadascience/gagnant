conv_body <- function(..., id = "conv-1") {
  list(
    object = "conversation.response", conversation_id = id, outputs = list(...),
    usage = list(prompt_tokens = 5, completion_tokens = 2, total_tokens = 7), new_field = "kept"
  )
}
output <- function(content) {
  list(type = "message.output", id = "msg-1", model = "m-1", role = "assistant", content = content)
}
call_entry <- function(arguments = '{"city":"Lyon"}', id = "call-1") {
  list(type = "function.call", id = "fc-1", tool_call_id = id, name = "get_weather", arguments = arguments)
}
get_weather <- function(city) paste("Rain in", city)
weather <- tool_function(get_weather, "Weather", list(
  type = "object", properties = list(city = list(type = "string")), required = "city"
))
data_of <- function(log, i) log$requests[[i]]$body$data

test_that("a conversation starts, and only what is new is sent after", {
  log <- local_api(json(conv_body(output("Hello"))), json(conv_body(output("Again"))))
  conv <- conversation_start("Hi", system = "Be brief", name = "test", temperature = 0, options = list(
    metadata = list(a = 1), completion_args = list(top_p = 0.5)
  ))
  expect_s3_class(conv, "gagnant_conversation")
  expect_equal(conv$new_field, "kept")
  expect_equal(chat_text(conv), "Hello")
  expect_equal(chat_usage(conv), tibble(model = "m-1", prompt_tokens = 5L, completion_tokens = 2L, connector_tokens = 0L, total_tokens = 7L))
  expect_output(print(conv), "conv-1, 7 tokens\nHello")

  body <- data_of(log, 1)
  expect_equal(body$inputs, list(message_entry("user", "Hi")))
  expect_equal(body[c("model", "instructions", "name", "metadata")], list(
    model = "mistral-small-latest", instructions = "Be brief", name = "test", metadata = list(a = 1)
  ))
  expect_equal(body$completion_args, list(temperature = 0, top_p = 0.5))
  expect_null(body$stream)

  expect_equal(chat_text(conversation_append(conv, "More")), "Again")
  expect_equal(data_of(log, 2), list(inputs = list(message_entry("user", "More"))))
  expect_equal(sent(log), c("POST /v1/conversations", "POST /v1/conversations/conv-1"))
})

test_that("documents and an earlier chat can start a conversation", {
  chat <- resp_chat(
    json(list(model = "m", choices = list(list(index = 0, message = list(role = "assistant", content = "A"))))),
    messages = list(list(role = "system", content = "Rules"), list(role = "user", content = "Q"))
  )
  log <- local_api(json(conv_body(output("x"))))
  conversation_start(chat, ocr_result(), "And?")
  body <- data_of(log, 1)
  expect_equal(body$instructions, "Rules")
  expect_equal(vapply(body$inputs, `[[`, "", "role"), c("user", "assistant", "user"))
  expect_equal(vapply(body$inputs[[3]]$content, `[[`, "", "type"), c("text", "text"))
})

test_that("a tool is asked for, run, and its result appended", {
  log <- local_api(json(conv_body(call_entry())), json(conv_body(output("Yes"))), json(conv_body(output("OK"))))
  conv <- conversation_start("Umbrella?", tools = weather)
  expect_equal(data_of(log, 1)$tools[[1]]$type, "function")
  expect_equal(chat_text(conv), "")
  expect_equal(chat_tool_calls(conv)$arguments, list(list(city = "Lyon")))
  expect_output(print(conv), "asks for get_weather")
  expect_error(conversation_append(conv, "Well?"), "waits for the results of 1 tool call")

  results <- chat_tool_results(conv, weather)
  expect_error(chat_complete(results), "conversation_append")
  final <- conversation_append(results)
  expect_equal(chat_text(final), "Yes")
  expect_equal(data_of(log, 2)$inputs, list(list(
    object = "entry", type = "function.result", tool_call_id = "call-1", result = "Rain in Lyon"
  )))

  conversation_append(conv, list(role = "tool", tool_call_id = "call-1", content = "No"))
  expect_equal(data_of(log, 3)$inputs[[1]]$result, "No")
})

test_that("structured data works", {
  log <- local_api(json(conv_body(output('{"x":[]}'))))
  conv <- conversation_start("a", schema = list(
    type = "object", properties = list(x = list(type = "array", items = list(type = "string")))
  ))
  expect_equal(data_of(log, 1)$completion_args$response_format$type, "json_schema")
  expect_identical(chat_data(conv), list(x = character()))
})

test_that("a conversation can restart from an entry", {
  log <- local_api(json(conv_body(output("a"), id = "conv-2")), json(conv_body(output("b"), id = "conv-3")))
  other <- conversation_restart("conv-1", from = "msg-1")
  expect_equal(conversation_id(other), "conv-2")
  expect_equal(data_of(log, 1), list(from_entry_id = "msg-1"))
  conversation_restart("conv-1", from = list(id = "msg-2"), "Again")
  expect_equal(data_of(log, 2)$inputs[[1]]$content, "Again")
  expect_equal(sent(log)[[1]], "POST /v1/conversations/conv-1/restart")
  expect_error(conversation_restart("conv-1", from = 1), "from")
})

test_that("the history is a tibble", {
  at <- "2025-05-27T11:34:40.142767Z"
  local_api(
    json(list(conversation_id = "conv-1", entries = list(
      list(type = "message.input", id = "1", role = "user", content = "Q", created_at = at),
      call_entry(),
      list(type = "function.result", id = "3", tool_call_id = "call-1", result = "Rain", created_at = at),
      list(type = "message.output", id = "4", role = "assistant", content = list(text_chunk("A"), text_chunk("B")))
    ))),
    json(list(conversation_id = "conv-1", entries = list()))
  )
  history <- conversation_history("conv-1")
  expect_equal(history$type, c("message.input", "function.call", "function.result", "message.output"))
  expect_equal(history$text, c("Q", NA, "Rain", "AB"))
  expect_equal(format(history$created_at[[1]], "%Y-%m-%d %H:%M:%S"), "2025-05-27 11:34:40")
  expect_equal(history$entry[[2]]$name, "get_weather")
  expect_equal(nrow(conversation_history("conv-1")), 0)
})

test_that("conversations are listed page by page, retrieved and deleted", {
  item <- function(i) list(object = "conversation", id = paste0("conv-", i), model = "m", name = NULL, created_at = "2025-05-27T11:34:40Z")
  log <- local_api(json(lapply(1:100, item)), json(lapply(101:120, item)), json(item(1)), httr2::response(204))
  all <- conversation_list()
  expect_equal(nrow(all), 120)
  expect_match(sent(log)[[2]], "page=1&page_size=100")
  conv <- conversation_get(all$conversation[[1]])
  expect_output(print(conv), "conv-1\nmodel: m")
  expect_equal(chat_text(conv), "")
  expect_null(conversation_delete(conv))
  expect_equal(sent(log)[3:4], c("GET /v1/conversations/conv-1", "DELETE /v1/conversations/conv-1"))
  expect_error(conversation_list(max = 0), "at least 1")
})

test_that("a reply can be streamed", {
  event <- function(type, ...) list(type = type, ...)
  log <- local_stream(
    event("conversation.response.started", conversation_id = "conv-1"),
    event("tool.execution.started", id = "t", output_index = 0, name = "web_search", arguments = '{"q":'),
    event("tool.execution.delta", id = "t", output_index = 0, name = "web_search", arguments = '"a"}'),
    event("tool.execution.done", id = "t", output_index = 0, name = "web_search", info = list(n = 1)),
    event("message.output.delta", id = "m", output_index = 1, model = "m-1", role = "assistant", content = "Par"),
    event("message.output.delta", id = "m", output_index = 1, content = list(text_chunk("is"))),
    event("message.output.delta", id = "m", output_index = 1, content = list(list(type = "tool_reference", title = "A"))),
    event("function.call.delta", id = "f", output_index = 2, name = "get_weather", tool_call_id = "c", arguments = '{"city":'),
    event("function.call.delta", id = "f", output_index = 2, name = "get_weather", tool_call_id = "c", arguments = '"Lyon"}'),
    event("conversation.response.done", usage = list(total_tokens = 7)),
    done = FALSE
  )
  expect_output(conv <- conversation_start("x", stream = TRUE), "^Paris$")
  expect_true(log$req$body$data$stream)
  expect_equal(log$closed, 1)
  expect_equal(conversation_id(conv), "conv-1")
  expect_equal(vapply(conv$outputs, `[[`, "", "type"), c("tool.execution", "message.output", "function.call"))
  expect_equal(conv$outputs[[1]]$arguments, '{"q":"a"}')
  expect_equal(conv$outputs[[2]]$content, list(text_chunk("Paris"), list(type = "tool_reference", title = "A")))
  expect_equal(chat_tool_calls(conv)$arguments, list(list(city = "Lyon")))
  expect_equal(chat_usage(conv)$total_tokens, 7L)
})

test_that("errors and early ends of a stream are reported", {
  local_stream(list(type = "conversation.response.error", message = "Overloaded", code = 3))
  expect_error(conversation_start("x", stream = identity), "Overloaded", class = "gagnant_error_stream")
  local_stream(list(type = "conversation.response.started", conversation_id = "conv-1"), done = FALSE)
  expect_warning(conv <- conversation_append("conv-1", "x", stream = identity), class = "gagnant_warning_incomplete")
  expect_equal(conversation_id(conv), "conv-1")
})

test_that("mistakes are found before anything is sent", {
  local_api()
  conv <- new_conversation(conv_body(output("a")))
  expect_error(chat_complete(conv, "b"), "conversation_append")
  expect_error(conversation_append(conv), "no prompt")
  expect_error(conversation_append(1, "a"), "must be a conversation")
  expect_error(conversation_append("conv-1", list(role = "system", content = "x"), "a"), "when the conversation starts")
  expect_error(conversation_start("a", options = list(inputs = "b")), "use the arguments")
  expect_error(conversation_start("a", options = list(completion_args = list(temperature = 1))), "completion_args")
  expect_error(conversation_start("a", stream = "yes"), "stream")
  tool_result <- structure(list(messages = list()), class = "gagnant_tool_results")
  expect_error(conversation_append(tool_result), "chat_complete")
})

test_that("API errors are reported, and a request that adds is not repeated", {
  log <- local_api(json(list(message = "Not found"), 404), json(list(message = "Down"), 503))
  expect_error(conversation_history("conv-1"), "Not found", class = "gagnant_error_http_404")
  expect_error(conversation_append("conv-1", "a"), "Down", class = "gagnant_error_http_503")
  expect_length(log$requests, 2)
})

test_that("chat_sources() lists what the reply refers to", {
  reference <- function(title, ...) list(type = "tool_reference", tool = "document_library", title = title, ...)
  conv <- new_conversation(conv_body(output(list(
    text_chunk("Up"), reference("a.pdf", url = "https://a.test", description = "A"),
    reference("b.pdf", url = NULL), reference("b.pdf", url = NULL), text_chunk(".")
  ))))
  expect_equal(chat_text(conv), "Up.")
  expect_equal(chat_sources(conv), tibble(
    title = c("a.pdf", "b.pdf"), url = c("https://a.test", NA), description = c("A", NA), tool = "document_library"
  ))
  none <- chat_sources(new_conversation(conv_body(output("Up"))))
  expect_equal(dim(none), c(0, 4))
  expect_error(chat_sources("a"), "must be a result of")
})

test_that("chat_usage() has the tokens of the tools that run at Mistral", {
  body <- conv_body(output("a"))
  body$usage$connector_tokens <- 10
  expect_equal(chat_usage(new_conversation(body))$connector_tokens, 10L)
  body$usage <- NULL
  expect_equal(chat_usage(new_conversation(body))$connector_tokens, NA_integer_)
})
