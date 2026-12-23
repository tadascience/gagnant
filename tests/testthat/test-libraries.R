library_body <- function(id = "lib-1", ...) {
  list(id = id, name = "Reports", created_at = "2025-07-10T11:42:59Z", owner_type = "Workspace",
       total_size = 10, nb_documents = 2, ...)
}
document_body <- function(id = "doc-1", status = "done", ...) {
  list(id = id, library_id = "lib-1", name = paste0(id, ".pdf"), size = 10, process_status = status,
       number_of_pages = 3, created_at = "2025-07-10T11:43:01Z", ...)
}
documents_body <- function(..., more = FALSE) {
  list(pagination = list(has_more = more), data = list(...))
}

test_that("a library is created, retrieved and deleted", {
  log <- local_api(json(library_body(new_field = "kept"), 201), json(library_body()), json(library_body()), httr2::response(204))
  lib <- library_create("Reports", description = "d", owner = "user", chunk_size = 512)
  expect_equal(log$requests[[1]]$body$data, list(name = "Reports", description = "d", owner_type = "User", chunk_size = 512))
  expect_equal(lib$new_field, "kept")
  expect_output(print(lib), "Reports\nid: +lib-1\ndocuments: 2\nowner: +Workspace")
  library_get(lib)
  expect_null(library_delete(lib))
  library_delete("lib-1")
  expect_equal(sent(log), c("POST /v1/libraries", "GET /v1/libraries/lib-1", rep("DELETE /v1/libraries/lib-1", 2)))
})

test_that("libraries are listed with the token of the next page", {
  log <- local_api(
    json(list(data = list(library_body()), next_page_token = "abc")),
    json(list(data = list(library_body("lib-2")), next_page_token = NULL)),
    json(list(data = list()))
  )
  libs <- library_list(search = "rep")
  expect_equal(libs$id, c("lib-1", "lib-2"))
  expect_s3_class(libs$library[[1]], "gagnant_library")
  expect_match(sent(log)[[1]], "search=rep")
  expect_no_match(sent(log)[[1]], "page=|page_token")
  expect_match(sent(log)[[2]], "page_token=abc")
  expect_equal(nrow(library_list()), 0)
})

test_that("files and folders are uploaded", {
  dir <- withr::local_tempdir()
  dir.create(file.path(dir, "sub"))
  for (file in c("a.pdf", "sub/b.docx", ".hidden.pdf", "data.rds")) writeLines("x", file.path(dir, file))
  other <- withr::local_tempfile(fileext = ".html", lines = "x")

  log <- local_api(json(document_body("doc-1", "todo"), 201), json(document_body("doc-2", "todo")), json(document_body("doc-3", "todo")))
  docs <- library_upload("lib-1", c(dir, file.path(dir, "a.pdf"), other))
  expect_equal(docs$id, c("doc-1", "doc-2", "doc-3"))
  expect_equal(docs$status, rep("todo", 3))
  expect_equal(unique(sent(log)), "POST /v1/libraries/lib-1/documents")
  uploaded <- vapply(log$requests, function(req) basename(req$body$data$file$path), "")
  expect_equal(uploaded, c("a.pdf", "b.docx", basename(other)))
})

test_that("an upload that fails says what was uploaded", {
  dir <- withr::local_tempdir()
  for (file in c("a.pdf", "b.pdf", "c.pdf")) writeLines("x", file.path(dir, file))
  log <- local_api(json(document_body()), json(list(message = "Too large"), 413), json(list(message = "Bad"), 422))
  cnd <- expect_error(library_upload("lib-1", dir), "1 of 3 documents", class = "gagnant_error_http_413")
  expect_match(conditionMessage(cnd), "b.pdf")
  expect_match(conditionMessage(cnd$parent), "Too large")
  expect_error(library_upload("lib-1", file.path(dir, "a.pdf")), "Bad", class = "gagnant_error_http_422")
  expect_length(log$requests, 3)
})

test_that("documents are listed page by page, read and removed", {
  log <- local_api(
    json(documents_body(document_body(), more = TRUE)), json(documents_body(document_body("doc-2"))),
    json(list(text = "Hello")), httr2::response(204)
  )
  docs <- library_documents("lib-1")
  expect_equal(docs$name, c("doc-1.pdf", "doc-2.pdf"))
  expect_equal(docs$pages, c(3L, 3L))
  expect_match(sent(log)[[2]], "page=1")
  doc <- docs$document[[2]]
  expect_output(print(doc), "doc-2.pdf\nid: +doc-2\nstatus: done\npages: +3")
  expect_equal(library_text(doc), "Hello")
  expect_null(library_remove(doc))
  expect_equal(sent(log)[3:4], c(
    "GET /v1/libraries/lib-1/documents/doc-2/text_content", "DELETE /v1/libraries/lib-1/documents/doc-2"
  ))
})

test_that("library_wait() waits for all the documents", {
  log <- local_api(
    json(documents_body(document_body(), document_body("doc-2", "waiting_for_capacity"))),
    json(documents_body(document_body(), document_body("doc-2", "in_progress"))),
    json(documents_body(document_body(), document_body("doc-2")))
  )
  out <- withVisible(library_wait("lib-1", interval = 0))
  expect_false(out$visible)
  expect_equal(out$value$status, c("done", "done"))
  expect_length(log$requests, 3)
})

test_that("library_wait() reports failures and has a limit", {
  local_api(
    json(documents_body(document_body(), document_body("doc-2", "error"))),
    json(documents_body(document_body("doc-1", "todo"), document_body("doc-2"))),
    json(documents_body())
  )
  expect_warning(library_wait("lib-1"), "doc-2.pdf", class = "gagnant_warning_not_processed")
  expect_error(library_wait("lib-1", timeout = 0), "1 of 2 documents", class = "gagnant_error_timeout")
  expect_equal(nrow(library_wait("lib-1")), 0)
})

test_that("a conversation can search libraries", {
  answer <- list(conversation_id = "conv-1", outputs = list(
    list(type = "tool.execution", name = "document_library", arguments = "{}"),
    list(type = "message.output", content = "Up")
  ))
  log <- local_api(json(answer), json(answer))
  get_year <- function() 2025
  conv <- conversation_start("Revenue?", library = new_library(library_body()), tools = tool_function(get_year, "Year"))
  expect_equal(chat_text(conv), "Up")
  expect_equal(nrow(chat_tool_calls(conv)), 0)
  tools <- log$requests[[1]]$body$data$tools
  expect_equal(vapply(tools, `[[`, "", "type"), c("function", "document_library"))
  conversation_start("Revenue?", library = list(new_library(library_body()), "lib-2"))
  expect_match(req_body(log$requests[[2]]), '"tools":[{"type":"document_library","library_ids":["lib-1","lib-2"]}]', fixed = TRUE)
})

test_that("mistakes are found before anything is sent", {
  local_api()
  expect_error(library_create(1), "name")
  expect_error(library_create("a", owner = "me"), "owner")
  expect_error(library_create("a", chunk_size = 10), "256")
  expect_error(library_get(1), "must be a library")
  expect_error(library_upload("lib-1", "nope.pdf"), "nope.pdf")
  expect_error(library_upload("lib-1", withr::local_tempdir()), "no documents")
  expect_error(library_text("doc-1"), "document")
  expect_error(library_wait("lib-1", timeout = "a"), "timeout")
  expect_error(conversation_start("a", library = 1), "must be a library")
  expect_error(conversation_start("a", library = list()), "at least one")
})
