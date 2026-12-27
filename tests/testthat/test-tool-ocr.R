local_reports <- function(env = parent.frame()) {
  root <- withr::local_tempdir(.local_envir = env)
  dir <- file.path(root, "reports")
  dir.create(file.path(dir, "2025"), recursive = TRUE)
  for (file in c("reports/a.pdf", "reports/2025/b.PDF", "reports/.hidden.pdf", "reports/key.env", "secret.pdf")) {
    writeLines(file, file.path(root, file))
  }
  dir
}

test_that("the tool lists the documents, and only those", {
  read <- tool_ocr(local_reports())
  expect_equal(read(), "Documents:\n- 2025/b.PDF\n- a.pdf")
  expect_equal(tool_ocr(withr::local_tempdir())(), "There are no documents.")
})

test_that("a document is uploaded, read, and processed once", {
  log <- local_api(json(file_body()), json(ocr_body()), json(list(deleted = TRUE)))
  read <- tool_ocr(local_reports(), table_format = "markdown")
  text <- read("a.pdf")
  expect_match(text, "^<document source=\"a.pdf\">\n<page number=\"1\">")
  expect_equal(log$requests[[2]]$body$data$table_format, "markdown")
  expect_equal(sent(log)[[3]], "DELETE /v1/files/file-1")

  second <- read("./a.pdf", pages = 2)
  expect_length(log$requests, 3)
  expect_no_match(second, "First page")
  expect_match(second, "<page number=\"2\">", fixed = TRUE)
  expect_match(second, "This is 1 of 2 pages")
})

test_that("the model is told to read another document while there are some left", {
  local_api(
    json(file_body()), json(ocr_body()), json(list(deleted = TRUE)),
    json(file_body()), json(ocr_body()), json(list(deleted = TRUE))
  )
  read <- tool_ocr(local_reports(), max_pages = 1)
  hint <- "If the answer is not in this document, read another one."

  first <- read("a.pdf")
  expect_match(first, "This is 1 of 2 pages.*\n\nIf the answer")
  expect_match(read("a.pdf", pages = 2), hint, fixed = TRUE)
  expect_no_match(read("2025/b.PDF"), hint, fixed = TRUE)
  expect_no_match(read("a.pdf"), hint, fixed = TRUE)
})

test_that("a document alone in its folder has no such hint", {
  local_api(json(file_body()), json(ocr_body()), json(list(deleted = TRUE)))
  dir <- withr::local_tempdir()
  writeLines("a", file.path(dir, "a.pdf"))
  text <- tool_ocr(dir)("a.pdf")
  expect_match(text, "First page")
  expect_no_match(text, "read another one")
})

test_that("a file that changed is processed again", {
  log <- local_api(
    json(file_body()), json(ocr_body()), json(list(deleted = TRUE)),
    json(file_body()), json(ocr_body()), json(list(deleted = TRUE))
  )
  dir <- local_reports()
  read <- tool_ocr(dir)
  read("a.pdf")
  writeLines("changed", file.path(dir, "a.pdf"))
  read("a.pdf")
  expect_length(log$requests, 6)
})

test_that("nothing outside of the folder can be read", {
  local_api()
  dir <- local_reports()
  secret <- file.path(dirname(dir), "secret.pdf")
  read <- tool_ocr(dir)
  paths <- list(
    "../secret.pdf", "2025/../../secret.pdf", "./../secret.pdf", secret, "~/secret.pdf",
    ".hidden.pdf", "key.env", "nope.pdf", "2025", "", NA_character_, c("a.pdf", "a.pdf"), 1
  )
  for (path in paths) expect_error(read(path), "no such document")
})

test_that("links that lead outside of the folder cannot be read", {
  skip_on_os("windows")
  local_api()
  dir <- local_reports()
  outside <- file.path(dirname(dir), "outside")
  dir.create(outside)
  writeLines("x", file.path(outside, "c.pdf"))
  file.symlink(file.path(dirname(dir), "secret.pdf"), file.path(dir, "link.pdf"))
  file.symlink(outside, file.path(dir, "folder"))
  file.symlink(file.path(dir, "key.env"), file.path(dir, "env.pdf"))
  file.symlink(file.path(dir, "a.pdf"), file.path(dir, "same.pdf"))

  read <- tool_ocr(dir)
  expect_equal(read(), "Documents:\n- 2025/b.PDF\n- a.pdf\n- same.pdf")
  for (path in c("link.pdf", "folder/c.pdf", "env.pdf")) expect_error(read(path), "no such document")
})

test_that("a folder that is itself a link works", {
  skip_on_os("windows")
  dir <- local_reports()
  link <- file.path(dirname(dir), "link")
  file.symlink(dir, link)
  expect_match(tool_ocr(link)(), "a.pdf")
})

test_that("the number of pages is limited", {
  local_api(json(file_body()), json(ocr_body()), json(list(deleted = TRUE)))
  read <- tool_ocr(local_reports(), max_pages = 1)
  expect_match(read("a.pdf"), "This is 1 of 2 pages")
  expect_error(read("a.pdf", pages = 1:2), "At most 1 page")
  expect_error(read("a.pdf", pages = 3), "has 2 pages")
  expect_error(read("a.pdf", pages = "x"), "has 2 pages")
})

test_that("it works in chat_complete()", {
  call <- list(id = "c1", `function` = list(name = "read_document", arguments = '{"path":"a.pdf","pages":[1]}'))
  reply <- function(message) json(list(model = "m", choices = list(list(index = 0, message = message))))
  log <- local_api(
    reply(list(role = "assistant", content = "", tool_calls = list(call))),
    json(file_body()), json(ocr_body()), json(list(deleted = TRUE)),
    reply(list(role = "assistant", content = "Title"))
  )
  tool <- tool_ocr(local_reports())
  asked <- chat_complete("Title of a.pdf?", tools = tool)
  expect_length(log$requests, 1)
  final <- asked |> chat_tool_results(tool) |> chat_complete(tools = tool)
  expect_equal(chat_text(final), "Title")
  expect_match(log$requests[[5]]$body$data$messages[[3]]$content, "First page")
})

test_that("mistakes are reported when the tool is created", {
  expect_error(tool_ocr("nope"), "exists")
  expect_error(tool_ocr(tempdir(), pages = 1), "arguments of")
  expect_error(tool_ocr(tempdir(), max_pages = 0), "at least 1")
})
