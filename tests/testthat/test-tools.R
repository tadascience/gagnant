city_schema <- r"({"type": "object", "properties": {"city": {"type": "string"}}, "required": ["city"]})"
get_weather <- function(city, secret = "no") paste0("Rain in ", city, ", secret: ", secret)
weather <- function() tool_function(get_weather, "Current weather", city_schema)

asks <- function(..., name = "get_weather") {
  calls <- lapply(list(...), function(arguments) {
    list(id = paste0("call-", nchar(arguments)), type = "function", `function` = list(name = name, arguments = arguments))
  })
  list(model = "m", choices = list(list(
    index = 0, finish_reason = "tool_calls",
    message = list(role = "assistant", content = "", tool_calls = calls)
  )))
}
says <- function(text) {
  list(model = "m", choices = list(list(
    index = 0, finish_reason = "stop", message = list(role = "assistant", content = text)
  )))
}

test_that("a tool is asked for, run, and its result sent back", {
  log <- local_api(json(asks('{"city":"Lyon"}')), json(says("Yes")))
  reply <- chat_complete("Umbrella?", tools = weather())
  sent <- req_body(log$requests[[1]])
  expect_match(sent, '"tools":[{"type":"function","function":{"name":"get_weather","description":"Current weather"', fixed = TRUE)
  expect_match(sent, '"required":["city"]', fixed = TRUE)

  calls <- chat_tool_calls(reply)
  expect_equal(calls$name, "get_weather")
  expect_equal(calls$arguments, list(list(city = "Lyon")))

  results <- reply |> chat_tool_results(weather())
  expect_false(results$results$is_error)
  expect_output(print(results), "1 result\nget_weather: Rain in Lyon")
  final <- results |> chat_complete(tools = weather())
  expect_equal(chat_text(final), "Yes")
  expect_equal(nrow(chat_tool_calls(final)), 0)

  messages <- log$requests[[2]]$body$data$messages
  expect_equal(vapply(messages, `[[`, "", "role"), c("user", "assistant", "tool"))
  expect_equal(messages[[3]], list(
    role = "tool", tool_call_id = calls$id, name = "get_weather", content = "Rain in Lyon, secret: no"
  ))
})

test_that("nothing runs until chat_tool_results()", {
  ran <- FALSE
  danger <- function() ran <<- TRUE
  tool <- tool_function(danger, "Danger")
  local_api(json(asks("{}", name = "danger")))
  reply <- chat_complete("x", tools = tool)
  chat_tool_calls(reply)
  capture.output(print(reply))
  expect_false(ran)
  chat_tool_results(reply, tool)
  expect_true(ran)
})

test_that("only described arguments are accepted", {
  run <- function(arguments) {
    expect_warning(
      out <- chat_tool_results(resp_chat(json(asks(arguments))), weather()),
      class = "gagnant_warning_tool_failed"
    )
    expect_true(out$results$is_error)
    out$results$content
  }
  expect_equal(run('{"city":"Lyon","secret":"yes"}'), "Error: Unknown arguments: secret.")
  expect_equal(run("{}"), "Error: Missing arguments: city.")
  expect_match(run('{"city":'), "not a valid JSON object")
  expect_match(run("[1]"), "not a valid JSON object")
})

test_that("a function that fails tells the model, without the key", {
  withr::local_envvar(MISTRAL_API_KEY = "s3cret-key")
  fail <- function() stop("Bad key s3cret-key")
  tool <- tool_function(fail, "Fails")
  cnd <- expect_warning(
    out <- chat_tool_results(resp_chat(json(asks("{}", name = "fail"))), tool),
    class = "gagnant_warning_tool_failed"
  )
  expect_equal(out$results$content, "Error: Bad key <REDACTED>")
  expect_no_match(conditionMessage(cnd), "s3cret-key")
})

test_that("nothing runs when a tool is missing", {
  ran <- FALSE
  known <- function() ran <<- TRUE
  body <- asks("{}", "{ }", name = "known")
  body$choices[[1]]$message$tool_calls[[2]][["function"]]$name <- "other"
  expect_error(chat_tool_results(resp_chat(json(body)), tool_function(known, "d")), "other")
  expect_false(ran)
  expect_error(chat_tool_results(resp_chat(json(says("a"))), weather()), "does not ask")
})

test_that("calls must be answered, and can be answered by hand", {
  log <- local_api(json(asks('{"city":"Lyon"}')), json(says("OK")))
  reply <- chat_complete("Umbrella?", tools = weather())
  expect_error(chat_complete("And Paris?", reply), "waits for the results of 1 tool call")
  chat_complete(reply, list(role = "tool", tool_call_id = "call-15", content = "Not allowed."))
  expect_equal(log$requests[[2]]$body$data$messages[[3]]$content, "Not allowed.")
})

test_that("results are sent as text or JSON", {
  expect_equal(tool_content("a"), "a")
  expect_equal(tool_content(c("a", "b")), '["a","b"]')
  expect_equal(tool_content(list(x = 1, y = NULL)), '{"x":1,"y":null}')
  expect_equal(tool_content(data.frame(x = 1:2)), '[{"x":1},{"x":2}]')
  expect_match(tool_content(ocr_result()), "<page number=\"1\">", fixed = TRUE)
})

test_that("tools are checked", {
  expect_error(tool_function(function() 1, "d"), "name")
  expect_error(tool_function(1, "d", name = "a"), "must be a function")
  expect_error(tool_function(mean, "d", name = "a b"), "letters")
  expect_error(tool_function(get_weather, "d", r"({"type": "object", "properties": {"town": {}}})"), "town")
  expect_error(tool_function(get_weather, "d", "{"), "parameters.*not valid JSON")
  expect_error(as_tools(list(weather(), weather())), "same name")
  expect_error(as_tools(list(1)), "tool_function")
  expect_equal(tools_field(list(type = "web_search")), list(list(type = "web_search")))
  add <- tool_function(sum, "Adds", name = "add")
  expect_equal(tool_info(add)$name, "add")
  expect_equal(add(1, 2), 3)
  expect_output(print(weather()), "get_weather\\(city\\)")
})
