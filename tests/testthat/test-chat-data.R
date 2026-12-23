people_schema <- function() {
  list(
    type = "object",
    properties = list(people = list(
      type = "array",
      items = list(
        type = "object",
        properties = list(name = list(type = "string"), required = list(type = "boolean")),
        required = "name",
        additionalProperties = FALSE
      )
    )),
    required = "people"
  )
}

reply_with <- function(content, finish_reason = "stop") {
  resp_chat(json(list(model = "m", choices = list(list(
    index = 0, finish_reason = finish_reason, message = list(role = "assistant", content = content)
  )))))
}

test_that("a schema is sent in the format of the API", {
  log <- local_api(json(unclass(reply_with("{}"))))
  chat_complete("Who?", schema = people_schema())
  format <- log$requests[[1]]$body$data$response_format
  expect_equal(format$type, "json_schema")
  expect_true(format$json_schema$strict)

  sent <- req_body(log$requests[[1]])
  expect_match(sent, '"required":["people"]', fixed = TRUE)
  expect_match(sent, '"required":["name"]', fixed = TRUE)
  # a property named `required` stays an object
  expect_match(sent, '"required":{"type":"boolean"}', fixed = TRUE)
})

test_that("arrays and empty objects of a schema are kept", {
  to_json <- function(x) as.character(jsonlite::toJSON(as_schema(x), auto_unbox = TRUE))
  expect_equal(to_json(list(type = "string", enum = "a")), '{"type":"string","enum":["a"]}')
  expect_equal(to_json(list(type = "string", enum = c("a", "b"))), '{"type":"string","enum":["a","b"]}')
  expect_equal(to_json(list(type = "object", properties = list())), '{"type":"object","properties":{}}')
})

test_that("chat_data() gives tibbles, vectors and lists", {
  data <- chat_data(reply_with(
    '{"people":[{"name":"A","page":1,"tags":["x"]},{"name":"B","page":null,"tags":[]}],"years":[2020,2021],"note":null,"at":{"city":"Lyon"}}'
  ))
  expect_s3_class(data$people, "tbl_df")
  expect_equal(data$people$name, c("A", "B"))
  expect_equal(data$people$page, c(1L, NA))
  expect_equal(data$years, c(2020L, 2021L))
  expect_equal(data$at$city, "Lyon")
  expect_equal(chat_data(reply_with(list(list(type = "text", text = '{"a":1}'))))$a, 1L)
})

test_that("a reply without data is a clear error", {
  expect_error(chat_data(reply_with("Paris")), "schema", class = "gagnant_error_no_data")
  expect_error(chat_data(reply_with("12")), class = "gagnant_error_no_data")
  expect_error(chat_data(reply_with('{"a":', "length")), "max_tokens", class = "gagnant_error_no_data")
  expect_error(chat_data("a"), "must be a result of")
})

test_that("mistakes in the schema are found before anything is sent", {
  local_api()
  expect_error(chat_complete("a", schema = "{}"), "named list")
  expect_error(chat_complete("a", schema = list(1)), "named list")
  expect_error(chat_complete("a", schema = list(type = "array")), "top level")
  expect_error(
    chat_complete("a", schema = people_schema(), options = list(response_format = list())),
    "not both"
  )
})
