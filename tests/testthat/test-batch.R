job_body <- function(status = "SUCCESS", endpoint = "/v1/chat/completions", ...) {
  job <- list(
    id = "job-1", object = "batch", input_files = list("in-1"), endpoint = endpoint, model = "m", errors = list(),
    status = status, created_at = 1759500189, total_requests = 2, completed_requests = 2,
    succeeded_requests = 2, failed_requests = 0, output_file = "out-1"
  )
  changes <- list(...)
  job[names(changes)] <- changes
  job
}
jsonl <- function(...) {
  lines <- vapply(list(...), function(x) as.character(jsonlite::toJSON(x, auto_unbox = TRUE, null = "null")), "")
  httr2::response(200, body = charToRaw(enc2utf8(paste0(paste(lines, collapse = "\n"), "\n"))))
}
answer <- function(id, body, code = 200, error = NULL) {
  list(custom_id = id, response = list(status_code = code, body = body), error = error)
}
says <- function(text) list(model = "m", choices = list(list(index = 0, message = list(role = "assistant", content = text))))

# keeps the lines of the uploaded file, which is deleted after the upload
local_upload <- function(env = parent.frame()) {
  log <- new.env()
  original <- req_file_upload
  local_mocked_bindings(req_file_upload = function(path, purpose, ...) {
    log$purpose <- purpose
    log$lines <- lapply(readLines(path, encoding = "UTF-8"), jsonlite::parse_json)
    original(path, purpose, ...)
  }, .env = env)
  log
}

test_that("batch_chat() uploads the requests, and creates a job", {
  upload <- local_upload()
  log <- local_api(json(file_body("in-1")), json(job_body("QUEUED", completed_requests = 0)))
  job <- batch_chat(
    list(a = "Caf\u00e9?", list(ocr_result(), "Title?")), user = "Hi", assistant = "Hello",
    system = "Be brief", temperature = 0
  )
  expect_equal(upload$purpose, "batch")
  expect_equal(vapply(upload$lines, `[[`, "", "custom_id"), c("a", "2"))
  first <- upload$lines[[1]]$body
  expect_equal(first$temperature, 0L)
  expect_null(first$model)
  expect_equal(vapply(first$messages, `[[`, "", "role"), c("system", "user", "assistant", "user"))
  expect_equal(first$messages[[4]]$content, "Caf\u00e9?")
  expect_length(upload$lines[[2]]$body$messages[[4]]$content, 2)

  expect_equal(log$requests[[2]]$body$data, list(
    input_files = list("in-1"), endpoint = "/v1/chat/completions", model = "mistral-small-latest", timeout_hours = 24
  ))
  expect_output(print(job), "job-1\nstatus: +QUEUED\nrequests: 0 of 2 done")
})

test_that("batch_ocr() sends local documents inside of the batch", {
  upload <- local_upload()
  local_api(json(file_body("in-1")), json(job_body()), json(file_body("in-1")), json(job_body()))
  dir <- withr::local_tempdir()
  dir.create(file.path(dir, "b"))
  writeBin(charToRaw("x\n"), file.path(dir, "a.pdf"))
  writeBin(charToRaw("y\n"), file.path(dir, "b", "c.png"))
  batch_ocr(dir, pages = 1)
  expect_setequal(vapply(upload$lines, `[[`, "", "custom_id"), c("a.pdf", "b/c.png"))
  pdf <- Find(function(x) x$custom_id == "a.pdf", upload$lines)$body
  expect_equal(pdf$document, list(type = "document_url", document_url = "data:application/pdf;base64,eAo=", document_name = "a.pdf"))
  expect_equal(pdf$pages, list(0L))
  expect_null(pdf$model)
  png <- Find(function(x) x$custom_id == "b/c.png", upload$lines)$body
  expect_match(png$document$image_url, "^data:image/png;base64,")

  batch_ocr(list(new_file(file_body()), "https://a.test/x.pdf?key=1", file.path(dir, "a.pdf")))
  expect_equal(vapply(upload$lines, `[[`, "", "custom_id"), c("a.pdf", "https://a.test/x.pdf", "a.pdf-1"))
  expect_equal(upload$lines[[1]]$body$document, list(type = "file", file_id = "file-1"))
})

test_that("the requests are deleted when the job cannot be created", {
  log <- local_api(json(file_body("in-1")), json(list(message = "Bad model"), 400), json(list(deleted = TRUE)))
  expect_error(batch_chat("a"), "Bad model", class = "gagnant_error_http_400")
  expect_equal(sent(log)[[3]], "DELETE /v1/files/in-1")
})

test_that("results are in the order of the inputs, with failures", {
  request <- function(id, text) list(custom_id = id, body = list(
    messages = list(list(role = "user", content = text)),
    response_format = list(type = "json_schema", json_schema = list(schema = list(
      type = "object", properties = list(x = list(type = "array", items = list(type = "string")))
    )))
  ))
  log <- local_api(
    json(job_body(error_file = "err-1", failed_requests = 1)),
    jsonl(request("a", "A?"), request("b", "B?"), request("c", "C?")),
    jsonl(answer("c", says('{"x":[]}')), answer("a", says("Caf\u00e9"))),
    jsonl(answer("b", list(message = "Too long"), code = 400))
  )
  out <- batch_results("job-1")
  expect_equal(out$id, c("a", "b", "c"))
  expect_equal(out$error, c(NA, "Too long", NA))
  expect_null(out$result[[2]])
  expect_equal(chat_text(out$result[[1]]), "Caf\u00e9")
  expect_equal(chat_history(out$result[[1]])[[1]]$content, "A?")
  expect_identical(chat_data(out$result[[3]]), list(x = character()))
  expect_equal(sent(log)[2:4], paste0("GET /v1/files/", c("in-1", "out-1", "err-1"), "/content"))
})

test_that("results of other endpoints", {
  local_api(
    json(job_body(endpoint = "/v1/ocr")), jsonl(list(custom_id = "a.pdf", body = list())), jsonl(answer("a.pdf", ocr_body())),
    json(job_body(endpoint = "/v1/embeddings")), jsonl(list(custom_id = "1", body = list())),
    jsonl(answer("1", list(data = list(list(index = 1, embedding = 3:4), list(index = 0, embedding = 1:2))))),
    json(job_body("CANCELLED", endpoint = "/v1/moderations", output_file = NULL)),
    jsonl(list(custom_id = "1", body = list()))
  )
  doc <- batch_results("job-1")$result[[1]]
  expect_equal(ocr_pages(doc)$page, 1:2)
  expect_equal(attr(doc, "source"), "a.pdf")
  expect_equal(batch_results("job-1")$result[[1]], rbind(c(1, 2), c(3, 4)))
  cancelled <- batch_results("job-1")
  expect_match(cancelled$error, "no answer.*CANCELLED")
})

test_that("batch_wait() waits, warns about failures, and has a limit", {
  local_api(
    json(job_body("QUEUED")), json(job_body("RUNNING")), json(job_body()),
    json(job_body("FAILED", failed_requests = 2, errors = list(list(message = "Bad input", count = 2)))),
    json(job_body("RUNNING", completed_requests = 1))
  )
  out <- withVisible(batch_wait("job-1", interval = 0))
  expect_false(out$visible)
  expect_equal(out$value$status, "SUCCESS")
  expect_warning(batch_wait("job-1"), "Bad input", class = "gagnant_warning_batch_failed")
  expect_error(batch_wait("job-1", timeout = 0), "1 of 2 requests", class = "gagnant_error_timeout")
})

test_that("jobs are listed, cancelled, and deleted with their files", {
  log <- local_api(
    json(list(data = list(job_body()), total = 2)), json(list(data = list(job_body("RUNNING")), total = 2)),
    json(job_body("CANCELLATION_REQUESTED")),
    json(job_body()), json(list(message = "Not found"), 404), json(list(deleted = TRUE)), json(list(deleted = TRUE)),
    json(job_body("RUNNING")), json(job_body("RUNNING"))
  )
  jobs <- batch_list()
  expect_equal(jobs$status, c("SUCCESS", "RUNNING"))
  expect_equal(batch_cancel(jobs$job[[2]])$status, "CANCELLATION_REQUESTED")
  expect_null(batch_delete("job-1"))
  expect_equal(sent(log)[3:7], c(
    "POST /v1/batch/jobs/job-1/cancel", "GET /v1/batch/jobs/job-1",
    "DELETE /v1/files/in-1", "DELETE /v1/files/out-1", "DELETE /v1/batch/jobs/job-1"
  ))
  expect_error(batch_delete("job-1"), "batch_cancel")
  expect_error(batch_results("job-1"), "RUNNING", class = "gagnant_error_not_finished")
})

test_that("mistakes are found before anything is sent", {
  local_api()
  expect_error(batch_chat(1), "prompts")
  expect_error(batch_chat(c(a = "x", a = "y")), "unique")
  expect_error(batch_chat("a", timeout_hours = 0), "timeout_hours")
  expect_error(batch_ocr("nope.pdf"), "not found")
  expect_error(batch_ocr(withr::local_tempdir()), "no documents")
  expect_error(batch_ocr("https://a.test/x.pdf", keep = TRUE), "arguments of")
  expect_error(batch_create(list("a"), "/v1/embeddings", "m"), "named list")
  expect_error(batch_get(1), "must be a job")
})

test_that("an error that is JSON gives its message", {
  error <- function(message) answer_error(list(error = list(message = message), response = list(status_code = 400)), "SUCCESS")
  expect_equal(error('{"object":"error","message":"File could not be fetched","code":"3310"}'), "File could not be fetched")
  body <- '{"object":"error","message":"File could not be fetched"}'
  expect_equal(answer_error(list(response = list(status_code = 400, body = body)), "SUCCESS"), "File could not be fetched")
  expect_equal(error("{not JSON"), "{not JSON")
  expect_equal(error('{"code":"3310"}'), '{"code":"3310"}')
})
