execution <- function(status = "RUNNING", ...) {
  list(workflow_name = "report", execution_id = "e/1", status = status, start_time = "2026-12-23T10:00:00Z", ...)
}

test_that("workflows are listed and retrieved", {
  log <- local_api(
    json(list(workflows = list(list(id = "w1", name = "report", archived = FALSE)), next_cursor = "n")),
    json(list(workflows = list(list(id = "w2", name = "other", archived = TRUE)), next_cursor = NULL)),
    json(list(workflow = list(id = "w1", name = "report", active = TRUE)))
  )
  out <- workflow_list(tags = c("a", "b"))
  expect_equal(out$name, c("report", "other"))
  expect_match(log$requests[[1]]$url, "tags=a&tags=b", fixed = TRUE)
  expect_match(log$requests[[2]]$url, "cursor=n", fixed = TRUE)
  workflow <- workflow_get(out$workflow[[1]])
  expect_s3_class(workflow, "gagnant_workflow")
  expect_true(workflow$active)
  expect_equal(sent(log)[3], "GET /v1/workflows/w1")
})

test_that("a workflow is started and followed", {
  log <- local_api(json(execution()), json(execution("COMPLETED", result = list(n = 3))), json(list()), json(execution()))
  started <- workflow_start("report", input = list(month = "2026-12"))
  expect_equal(log$requests[[1]]$body$data, list(input = list(month = "2026-12")))
  done <- execution_get(started)
  expect_equal(done$result, list(n = 3))
  expect_match(log$requests[[2]]$url, "executions/e%2F1$")
  expect_null(execution_cancel(started))
  workflow_start("report", input = list())
  expect_equal(as.character(req_body(log$requests[[4]])), '{"input":{}}')
})

test_that("executions are listed, with or without a workflow", {
  log <- local_api(json(list(executions = list(execution()))), json(list(executions = list())))
  out <- execution_list()
  expect_equal(out$execution_id, "e/1")
  expect_s3_class(out$start_time, "POSIXct")
  expect_equal(nrow(execution_list(workflow = "report", status = "FAILED")), 0)
  expect_match(log$requests[[2]]$url, "workflow_identifier=report", fixed = TRUE)
})

test_that("an execution answers", {
  log <- local_api(json(list(message = "Signal accepted")), json(list(query_name = "progress", result = 0.5)))
  execution_signal("e1", "approve", input = list(ok = TRUE))
  expect_equal(log$requests[[1]]$body$data, list(name = "approve", input = list(ok = TRUE)))
  expect_equal(execution_query("e1", "progress")$result, 0.5)
})

test_that("a schedule is created, paused and deleted", {
  log <- local_api(json(list(schedule_id = "s1")), json(list()), json(list()))
  schedule <- schedule_create(list(cron_expressions = "0 9 * * 1"), "report")
  expect_equal(
    as.character(req_body(log$requests[[1]])),
    '{"schedule":{"cron_expressions":["0 9 * * 1"],"input":{}},"workflow_identifier":"report"}'
  )
  expect_null(schedule_pause(schedule))
  expect_equal(as.character(req_body(log$requests[[2]])), "{}")
  schedule_delete(schedule)
  expect_equal(sent(log)[2:3], c("POST /v1/workflows/schedules/s1/pause", "DELETE /v1/workflows/schedules/s1"))
  expect_error(schedule_create("0 9 * * 1", "report"), "named list")
})

test_that("API errors of workflows are R errors", {
  local_api(json(list(detail = "Workflow not found"), 404))
  expect_error(workflow_start("nothing"), "Workflow not found", class = "gagnant_error_http_404")
})
