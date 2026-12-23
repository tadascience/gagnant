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

test_that("arguments are described from the function", {
  f <- function(city, days = 3L, ratio = -0.5, all = TRUE, unit = c("c", "f"), note = NULL, ...) NULL
  schema <- tool_info(tool_function(f, "d"))$parameters
  expect_equal(schema$required, list("city"))
  expect_false(schema$additionalProperties)
  expect_equal(schema$properties, list(
    city = list(type = "string"),
    days = list(type = "integer"),
    ratio = list(type = "number"),
    all = list(type = "boolean"),
    unit = list(type = "string", enum = list("c", "f")),
    note = list(type = "string")
  ))

  none <- function() 1
  expect_equal(as.character(jsonlite::toJSON(tool_info(tool_function(none, "d"))$parameters, auto_unbox = TRUE)),
    '{"type":"object","properties":{},"additionalProperties":false}')
})

test_that("descriptions choose what the model can use", {
  tool <- tool_function(get_weather, "Current weather", list(city = "A city"))
  schema <- tool_info(tool)$parameters
  expect_equal(schema$properties, list(city = list(type = "string", description = "A city")))
  expect_warning(
    out <- chat_tool_results(resp_chat(json(asks('{"city":"Lyon","secret":"yes"}'))), tool),
    class = "gagnant_warning_tool_failed"
  )
  expect_match(out$results$content, "Unknown arguments: secret")
  expect_equal(tool_info(tool_function(get_weather, "d", c(city = "A city")))$parameters, schema)

  add <- function(x, y = 1, type = "a") x + y
  tool <- tool_function(add, "Adds", list(
    x = list(type = "number", description = "First"),
    y = list(minimum = 0),
    type = "Kind"
  ))
  expect_equal(tool_info(tool)$parameters$properties, list(
    x = list(type = "number", description = "First"),
    y = list(type = "number", minimum = 0),
    type = list(type = "string", description = "Kind")
  ))
  expect_output(print(tool), "* x: number, required. First\n* y: number\n* type: string. Kind", fixed = TRUE)
})

test_that("a JSON schema is sent as it is", {
  list_schema <- list(type = "object", properties = list(city = list(type = "string")), required = "city")
  expected <- tool_info(weather())$parameters
  expect_null(expected$additionalProperties)
  expect_equal(tool_info(tool_function(get_weather, "d", list_schema))$parameters, expected)
  expect_equal(tool_info(tool_function(get_weather, "d", jsonlite::toJSON(list_schema, auto_unbox = TRUE)))$parameters, expected)
})

test_that("describing a function does not run its defaults", {
  ran <- FALSE
  f <- function(x = {ran <<- TRUE}) x
  expect_error(tool_function(f, "d"), "does not tell its type")
  expect_false(ran)
  expect_equal(tool_info(tool_function(f, "d", list(x = list(type = "string"))))$parameters$properties$x, list(type = "string"))
  g <- function(x = NA) x
  expect_error(tool_function(g, "d"), "does not tell its type")
})

test_that("descriptions are checked", {
  expect_error(tool_function(get_weather, "d", list(town = "A town", city = "A city")), "town")
  expect_error(tool_function(get_weather, "d", list(secret = "A secret")), "must have city")
  expect_error(tool_function(get_weather, "d", list("A city")), "named list")
  expect_error(tool_function(get_weather, "d", list(city = 1)), "must be a description")
})

test_that("types have the names of R, and [] for several values", {
  f <- function(x) x
  type <- function(...) tool_info(tool_function(f, "d", list(x = list(...))))$parameters$properties$x
  for (name in c("int", "integer")) expect_equal(type(type = name), list(type = "integer"))
  for (name in c("dbl", "double", "numeric", "number")) expect_equal(type(type = name), list(type = "number"))
  for (name in c("bool", "lgl", "logical", "boolean")) expect_equal(type(type = name), list(type = "boolean"))
  for (name in c("string", "str", "chr", "character")) expect_equal(type(type = name), list(type = "string"))
  for (name in names(schema_types)) {
    expect_equal(type(type = paste0(name, "[]")), list(type = "array", items = type(type = name)))
  }

  expect_equal(
    type(type = "chr[]", enum = c("new", "sold"), description = "Status", minItems = 1),
    list(type = "array", items = list(type = "string", enum = list("new", "sold")), description = "Status", minItems = 1)
  )
  expect_equal(type(type = c("int", "null")), list(type = c("integer", "null")))
  expect_error(type(type = "date"), "unknown type.*date")
  expect_error(type(type = "int[][]"), "unknown type")
  expect_error(type(type = 1), "unknown type")
  expect_error(type(type = "int[]", items = list()), "both")
  several <- function(x = c(1, 2)) x
  expect_error(tool_function(several, "d"), "does not tell its type")
})

test_that("several values are a vector in the function", {
  received <- NULL
  f <- function(ids, status) { received <<- list(ids, status); "ok" }
  tool <- tool_function(f, "d", list(ids = list(type = "int[]", description = "Rows"), status = list(type = "chr[]", enum = c("a", "b"))))
  expect_output(print(tool), '* ids: integer[], required. Rows\n* status: several of "a", "b", required', fixed = TRUE)
  chat_tool_results(resp_chat(json(asks('{"ids":[3],"status":["a","b"]}', name = "f"))), tool)
  expect_equal(received, list(3L, c("a", "b")))
})

test_that("the function only runs with the right types", {
  ran <- 0
  f <- function(n, status = "new", ids = NULL, people = NULL) ran <<- ran + 1
  tool <- tool_function(f, "d", list(
    n = list(type = "int"),
    status = list(type = "chr", enum = c("new", "sold")),
    ids = list(type = "int[]"),
    people = list(type = "object[]", properties = list(name = "Name", age = list(type = "int")), required = "name")
  ))
  problem <- function(json) {
    expect_warning(out <- run_tool(tool, json), class = "gagnant_warning_tool_failed")
    expect_true(out$is_error)
    out$content
  }
  expect_equal(problem('{"n":"seven"}'), 'Error: `n` must be integer, not "seven".')
  expect_equal(problem('{"n":1.5}'), "Error: `n` must be integer, not 1.5.")
  expect_equal(problem('{"n":[1,2]}'), "Error: `n` must be integer, not [1,2].")
  expect_equal(problem('{"n":null}'), "Error: `n` must be integer, not null.")
  expect_equal(problem('{"n":1,"status":"old"}'), 'Error: `status` must be one of "new", "sold", not "old".')
  expect_equal(problem('{"n":1,"ids":[1,"a"]}'), 'Error: `ids[2]` must be integer, not "a".')
  expect_equal(problem('{"n":1,"people":[{"name":"Ada","age":"x"},{"age":1}]}'),
    'Error: `people[1].age` must be integer, not "x". `people[2]` must have name.')
  expect_equal(problem('{"n":true,"status":2}'), 'Error: `n` must be integer, not true. `status` must be one of "new", "sold", not 2.')
  expect_equal(ran, 0)
  expect_false(run_tool(tool, '{"n":1,"status":"sold","ids":[1,2]}')$is_error)
  expect_equal(ran, 1)
})

test_that("values have the type that was asked for", {
  received <- NULL
  f <- function(x, y = "default") { received <<- x; y }
  get <- function(json, ...) {
    tool <- tool_function(f, "d", list(x = list(...), y = "Text"))
    out <- run_tool(tool, json)
    expect_equal(out, list(content = "default", is_error = FALSE))
    received
  }
  expect_identical(get('{"x":3.0}', type = "int"), 3L)
  expect_identical(get('{"x":3}', type = "dbl"), 3)
  expect_identical(get('{"x":3000000000}', type = "int"), 3e9)
  expect_identical(get('{"x":3,"y":null}', type = "int[]"), 3L)
  expect_identical(get('{"x":[]}', type = "int[]"), integer())
  expect_identical(get('{"x":[]}', type = "chr[]"), character())
  expect_identical(get('{"x":[1,2.5]}', type = "dbl[]"), c(1, 2.5))
  expect_null(get('{"x":null}', type = c("int", "null")))
  expect_identical(get('{"x":[[],[1,2]]}', type = "array", items = list(type = "int[]")), list(integer(), 1:2))

  people <- list(name = list(type = "chr"), age = list(type = "dbl"), ids = list(type = "int[]"))
  expect_identical(
    get('{"x":[{"name":"Ada","age":36,"ids":[]},{"name":"Bob","age":41,"ids":[1,2]}]}', type = "object[]", properties = people)$ids,
    list(integer(), 1:2)
  )
  expect_identical(get('{"x":[]}', type = "object[]", properties = people[1:2]), tibble(name = character(), age = double()))
  expect_identical(get('{"x":{"name":"Ada","ids":[]}}', type = "object", properties = people), list(name = "Ada", ids = integer()))
  expect_identical(get('{"x":"anything"}', description = "Any", anyOf = list(list(type = "string"))), "anything")
})

test_that("arguments can already be an object", {
  f <- function(ids) paste(class(ids), length(ids))
  tool <- tool_function(f, "d", list(ids = list(type = "int[]")))
  expect_equal(run_tool(tool, list(ids = list(1L, 2L)))$content, "integer 2")
  expect_equal(run_tool(tool, list(ids = list()))$content, "integer 0")
})
