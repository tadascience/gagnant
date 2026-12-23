test_that("ocr() uploads a path, then deletes the file", {
  log <- local_api(json(file_body()), json(ocr_body()), json(list(deleted = TRUE)))
  doc <- ocr(local_pdf(), pages = 2)

  expect_equal(sent(log), c("POST /v1/files", "POST /v1/ocr", "DELETE /v1/files/file-1"))
  upload <- log$requests[[1]]$body$data
  expect_equal(as.character(upload[c("visibility", "expiry")]), c("user", "1"))
  body <- log$requests[[2]]$body$data
  expect_equal(body$document, list(type = "file", file_id = "file-1"))
  expect_equal(body$pages, list(1L))
  expect_false("table_format" %in% names(body))
  expect_s3_class(doc, "gagnant_ocr")
  expect_equal(doc$new_field, "kept")
})

test_that("ocr() deletes the file when OCR fails", {
  log <- local_api(json(file_body()), json(list(message = "Bad document"), 400), json(list(deleted = TRUE)))
  expect_error(ocr(local_pdf()), "Bad document", class = "gagnant_error_http_400")
  expect_equal(sent(log)[[3]], "DELETE /v1/files/file-1")
})

test_that("ocr() warns when the file cannot be deleted, and still gives the result", {
  local_api(json(file_body()), json(ocr_body()), json(list(message = "Oops"), 400))
  cnd <- expect_warning(doc <- ocr(local_pdf()), "file-1", class = "gagnant_warning_file_not_deleted")
  expect_equal(cnd$file_id, "file-1")
  expect_s3_class(doc, "gagnant_ocr")
})

test_that("ocr(keep = TRUE) keeps the file and reports its identifier", {
  log <- local_api(json(file_body()), json(ocr_body()))
  expect_message(ocr(local_pdf(), keep = TRUE), "file-1")
  expect_equal(as.character(log$requests[[1]]$body$data$visibility), "workspace")
  expect_null(log$requests[[1]]$body$data$expiry)
  expect_length(log$requests, 2)
})

test_that("ocr() never deletes a file that the user uploaded", {
  log <- local_api(json(ocr_body()))
  ocr(new_file(file_body("mine")))
  expect_equal(sent(log), "POST /v1/ocr")
  expect_equal(log$requests[[1]]$body$data$document$file_id, "mine")
})

test_that("ocr() sends URLs as documents or images", {
  log <- local_api(json(ocr_body()), json(ocr_body()))
  doc <- ocr("https://example.com/a.pdf?sig=abc")
  ocr("https://example.com/a.PNG?x=1")
  expect_equal(
    log$requests[[1]]$body$data$document,
    list(type = "document_url", document_url = "https://example.com/a.pdf?sig=abc")
  )
  expect_equal(log$requests[[2]]$body$data$document$type, "image_url")
  expect_false(any(grepl("sig=abc", capture.output(print(doc)))))
})

test_that("mistakes are found before anything is sent", {
  local_api()
  expect_error(ocr("reprot.pdf"), "File not found.*reprot.pdf", class = "gagnant_error_file_not_found")
  expect_error(ocr("497f6eca-6276-4993-bfeb-53cbbbba6f09"), class = "gagnant_error_file_not_found")
  expect_error(ocr(local_pdf(), pages = 0), "starting from 1")
  expect_error(ocr(local_pdf(), pages = "1-3"), "starting from 1")
  expect_error(ocr(local_pdf(), table_format = "csv"), "table_format")
  expect_error(ocr(local_pdf(), page = 1), class = "rlib_error_dots_nonempty")
  expect_error(ocr(1), "single string")
})

test_that("pages are sent as an array, even a single one", {
  withr::local_envvar(MISTRAL_API_KEY = "not-a-real-key")
  options <- ocr_options(list(
    model = "m", pages = 1, include_image_base64 = FALSE,
    extract_header = FALSE, extract_footer = FALSE, include_blocks = TRUE
  ))
  req <- req_ocr(list(type = "file", file_id = "x"), options)
  expect_match(req_body(req), "\"pages\":[0]", fixed = TRUE)
})
