test_that("file_upload() sends the file, and returns an object", {
  log <- local_api(json(file_body(new_field = "kept")))
  file <- file_upload(local_pdf(), visibility = "user")

  expect_equal(sent(log), "POST /v1/files")
  body <- log$requests[[1]]$body$data
  expect_equal(as.character(body$purpose), "ocr")
  expect_equal(as.character(body$visibility), "user")
  expect_null(body$expiry)
  expect_s3_class(file, "gagnant_file")
  expect_equal(file$new_field, "kept")
  expect_output(print(file), "a.pdf.*file-1.*1,200 bytes")
})

test_that("a file can expire", {
  log <- local_api(json(file_body()))
  file_upload(local_pdf(), expiry = 24)
  expect_equal(as.character(log$requests[[1]]$body$data$expiry), "24")
  expect_error(file_upload(local_pdf(), expiry = 400), "from 1 to 336")
})

test_that("file_upload() needs a file that exists", {
  local_api()
  expect_error(file_upload("nope.pdf"), class = "gagnant_error_file_not_found")
  expect_error(file_upload(tempdir()), "not a directory")
})

test_that("file_list() reads all the pages", {
  page <- function(ids, total) json(list(data = lapply(ids, file_body), object = "list", total = total))
  log <- local_api(page(paste0("a", 1:100), 102), page(c("b1", "b2"), 102))
  out <- file_list(purpose = "ocr", mimetypes = c("a/b", "c/d"))

  expect_equal(nrow(out), 102)
  expect_equal(out$id[c(1, 102)], c("a1", "b2"))
  expect_s3_class(out$file[[102]], "gagnant_file")
  expect_s3_class(out$created_at, "POSIXct")
  expect_match(sent(log)[[2]], "page=1&page_size=100&purpose=ocr", fixed = TRUE)
  expect_equal(lengths(regmatches(sent(log)[[1]], gregexpr("mimetypes=", sent(log)[[1]]))), 2)
})

test_that("file_list() handles no total, no file, and a maximum", {
  local_api(
    json(list(data = list(file_body()), object = "list")),
    json(list(data = list(), object = "list", total = 0)),
    json(list(data = list(file_body("x"), file_body("y")), object = "list", total = 50))
  )
  expect_equal(nrow(file_list()), 1)
  empty <- file_list()
  expect_equal(nrow(empty), 0)
  expect_type(empty$id, "character")
  expect_equal(file_list(max = 2)$id, c("x", "y"))
  expect_error(file_list(max = 0), "at least 1")
})

test_that("the other functions accept an object or an identifier", {
  log <- local_api(
    json(file_body()), json(list(url = "https://example.com/signed")),
    json(list(id = "file-1", deleted = TRUE))
  )
  file <- file_get("file-1")
  expect_equal(file_url(file, expiry = 2), "https://example.com/signed")
  expect_null(file_delete(file))
  expect_equal(sent(log), c(
    "GET /v1/files/file-1", "GET /v1/files/file-1/url?expiry=2", "DELETE /v1/files/file-1"
  ))
  expect_error(file_delete(1), "identifier")
})

test_that("file_download() saves the content, and does not overwrite by default", {
  local_api(
    httr2::response(body = as.raw(1:3)),
    json(list(detail = "Not found"), 404)
  )
  path <- withr::local_tempfile()
  expect_equal(file_download("file-1", path), path)
  expect_equal(readBin(path, "raw", 10), as.raw(1:3))
  expect_error(file_download("file-1", path), "already exists")

  other <- withr::local_tempfile()
  expect_error(file_download("file-2", other), class = "gagnant_error_http_404")
  expect_false(file.exists(other))
})
