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

test_that("a schema can be JSON, for the same request as a list", {
  schema <- r"({
    "type": "object",
    "properties": {
      "people": {
        "type": "array",
        "items": {
          "type": "object",
          "properties": {"name": {"type": "string"}, "required": {"type": "boolean"}},
          "required": ["name"],
          "additionalProperties": false
        }
      }
    },
    "required": ["people"]
  })"
  expect_equal(schema_format(schema), schema_format(people_schema()))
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

test_that("chat_data() never opens a reply that is a path or a URL", {
  path <- withr::local_tempfile(lines = '{"secret": 1}', fileext = ".json")
  expect_error(chat_data(reply_with(path)), class = "gagnant_error_no_data")
  expect_error(chat_data(reply_with(paste0("file://", path))), class = "gagnant_error_no_data")
})

test_that("a reply without data is a clear error", {
  expect_error(chat_data(reply_with("Paris")), "schema", class = "gagnant_error_no_data")
  expect_error(chat_data(reply_with("12")), class = "gagnant_error_no_data")
  expect_error(chat_data(reply_with('{"a":', "length")), "max_tokens", class = "gagnant_error_no_data")
  expect_error(chat_data("a"), "must be a result of")
})

test_that("mistakes in the schema are found before anything is sent", {
  local_api()
  expect_error(chat_complete("a", schema = "{}"), "top level")
  expect_error(chat_complete("a", schema = r"({"type": )"), "not valid JSON")
  expect_error(chat_complete("a", schema = "schema.json"), "not valid JSON")
  expect_error(chat_complete("a", schema = "[1]"), "named list")
  expect_error(chat_complete("a", schema = list(1)), "named list")
  expect_error(chat_complete("a", schema = list(type = "array")), "top level")
  expect_error(
    chat_complete("a", schema = people_schema(), options = list(response_format = list())),
    "not both"
  )
})

# the data of a reply to a prompt with this schema for `x`
data_for <- function(content, x) {
  local_api(json(unclass(reply_with(content))))
  schema <- list(type = "object", properties = list(x = x), required = "x")
  chat_data(chat_complete("a", schema = schema))$x
}

test_that("an empty table has the columns of the schema", {
  person <- list(type = "object", properties = list(
    name = list(type = "string"),
    page = list(type = c("integer", "null")),
    score = list(anyOf = list(list(type = "number"), list(type = "null"))),
    ok = list(type = "boolean"),
    role = list(enum = c("a", "b")),
    tags = list(type = "array", items = list(type = "string")),
    at = list(type = "object", properties = list(city = list(type = "string"))),
    any = list(description = "Anything")
  ))
  expected <- tibble(
    name = character(), page = integer(), score = double(), ok = logical(),
    role = character(), tags = list(), at = tibble(city = character()), any = logical()
  )
  expect_identical(data_for('{"x":[]}', list(type = "array", items = person)), expected)
  expect_identical(data_for('{"x":[]}', list(type = c("array", "null"), items = person)), expected)
  expect_null(data_for('{"x":null}', list(type = c("array", "null"), items = person)))
})

test_that("an empty array of values has their type", {
  array_of <- function(...) list(type = "array", items = list(...))
  expect_identical(data_for('{"x":[]}', array_of(type = "string")), character())
  expect_identical(data_for('{"x":[]}', array_of(type = "number")), double())
  expect_identical(data_for('{"x":[]}', array_of(type = c("string", "integer"))), list())
  expect_identical(data_for('{"x":[]}', list(type = "array")), list())
  expect_identical(data_for('{"x":[[],["a"]]}', array_of(type = "array", items = list(type = "string"))), list(character(), "a"))
})

test_that("empty arrays inside of a table follow the schema", {
  people <- list(type = "array", items = list(type = "object", properties = list(
    tags = list(type = "array", items = list(type = "string")),
    jobs = list(type = "array", items = list(type = "object", properties = list(title = list(type = "string")))),
    at = list(type = "object", properties = list(zip = list(type = "array", items = list(type = "integer"))))
  )))
  data <- data_for(
    '{"x":[{"tags":[],"jobs":[],"at":{"zip":[]}},{"tags":["a"],"jobs":[{"title":"b"}],"at":{"zip":[1]}}]}',
    people
  )
  expect_identical(data$tags, list(character(), "a"))
  expect_identical(data$jobs, list(tibble(title = character()), tibble(title = "b")))
  expect_identical(data$at$zip, list(integer(), 1L))

  data <- data_for('{"x":[{"tags":[],"jobs":[],"at":{"zip":[]}},{"tags":[],"jobs":null,"at":{"zip":[]}}]}', people)
  expect_identical(data$tags, list(character(), character()))
  expect_identical(data$jobs, list(tibble(title = character()), NULL))
  expect_identical(data$at$zip, list(integer(), integer()))
})

test_that("an empty object stays a list, and a reply without a schema is read as it is", {
  expect_identical(data_for('{"x":{}}', list(type = "object", properties = list(a = list(type = "string")))), set_names(list(), character()))
  expect_identical(chat_data(reply_with('{"x":[]}'))$x, list())
})

test_that("chat_data() says what to do when the answer is repeated", {
  local_api(json(list(choices = list(list(index = 0, finish_reason = "stop", message = list(role = "assistant", content = '{"a":1}{"a":1}'))))))
  schema <- list(type = "object", properties = list(a = list(type = "integer")))
  expect_error(chat_data(chat_complete("Hi", schema = schema)), "without them", class = "gagnant_error_no_data")
})
