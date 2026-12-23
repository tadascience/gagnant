prompt_body <- function(id = "p1", ...) {
  list(
    id = id, name = "reply", definition = list(content = "Hi {{name}}"), version = 1, sharingScope = "private",
    createdAt = "2026-12-23T10:00:00.123Z", new_field = "kept", ...
  )
}

test_that("generated functions create, retrieve, change and delete", {
  log <- local_api(
    json(prompt_body()), json(prompt_body()), json(prompt_body()), json(list(version = 2)), json(prompt_body()),
    httr2::response(204)
  )
  prompt <- prompt_create("reply", "Hi {{name}}", sharing_scope = "private", aliases = "staging")
  expect_s3_class(prompt, c("gagnant_prompt", "gagnant_object"), exact = TRUE)
  expect_equal(prompt$new_field, "kept")
  expect_equal(log$requests[[1]]$body$data, list(
    name = "reply", definition = list(content = "Hi {{name}}"), sharingScope = "private", aliases = list("staging")
  ))
  expect_output(print(prompt), "<gagnant_prompt>\nid: p1.*and: definition")

  prompt_get("prompt:reply", version = 3)
  prompt_update(prompt, title = "Reply")
  expect_s3_class(prompt_version_create(prompt, list(content = "Hello")), "gagnant_prompt_version")
  prompt_version_update(prompt, 2, aliases = character())
  expect_equal(log$requests[[5]]$body$data, list(aliases = list(values = list())))
  expect_invisible(expect_null(prompt_delete(prompt)))
  expect_equal(sent(log), c(
    "POST /v2/prompts", "GET /v2/prompts/prompt%3Areply?version=3", "PATCH /v2/prompts/p1",
    "POST /v2/prompts/p1/versions", "PATCH /v2/prompts/p1/versions/2", "DELETE /v2/prompts/p1"
  ))
})

test_that("generated lists follow the pages, and have typed columns", {
  log <- local_api(
    json(list(data = list(prompt_body("a"), prompt_body("b")), nextPageToken = "t")),
    json(list(data = list(prompt_body("c")), nextPageToken = "")),
    json(list(data = list()))
  )
  out <- prompt_list(search = "x")
  expect_equal(out$id, c("a", "b", "c"))
  expect_equal(out$sharing_scope, rep("private", 3))
  expect_equal(format(out$created_at[[1]], "%Y-%m-%d %H:%M"), "2026-12-23 10:00")
  expect_s3_class(out$prompt[[1]], "gagnant_prompt")
  expect_equal(sent(log), c("GET /v2/prompts?search=x&pageSize=100", "GET /v2/prompts?search=x&pageSize=100&pageToken=t"))
  none <- prompt_list()
  expect_equal(names(none), names(out))
  expect_equal(nrow(none), 0)
  expect_type(none$version, "integer")
})

test_that("list_api() follows numbered pages, nested items, and stops", {
  page <- function(...) json(list(runs = list(results = lapply(list(...), function(id) list(id = id)))))
  log <- local_api(page("a", "b"), page("c"), page(), page("a", "b"))
  list_runs <- function(max = Inf) {
    list_api(
      "runs", items = c("runs", "results"), columns = c(id = "character"), class = "gagnant_run",
      pages = list(type = "page", size = "page_size", at = "page", first = 1), max = max
    )
  }
  expect_equal(list_runs()$id, c("a", "b", "c"))
  expect_equal(sent(log), paste0("GET /runs?page_size=100&page=", 1:3))
  expect_equal(list_runs(max = 1)$id, "a")
})

test_that("generated functions report errors", {
  local_api(json(list(message = "No such prompt"), 404))
  expect_error(prompt_get("x"), "No such prompt", class = "gagnant_error_http_404")
  expect_error(prompt_get(1), "gagnant_prompt")
  expect_error(prompt_get("x", "y"), class = "rlib_error_dots_nonempty")
  expect_error(prompt_version_update("x", 1.5), "version")
})
