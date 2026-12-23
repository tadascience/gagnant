test_that("ocr_pages() has one row per page, counted from 1", {
  pages <- ocr_pages(ocr_result())
  expect_equal(pages$page, 1:2)
  expect_equal(pages$header, c("Top", NA))
  expect_equal(pages$width, c(1700L, NA))
  expect_equal(lengths(pages$images), c(0, 1))
})

test_that("tables are put back in the text", {
  expect_equal(
    ocr_markdown(ocr_result()),
    "# Title\n\nFirst page\n\nBefore\n\n| a \\1 |\n\n![img-0.png](img-0.png)"
  )
  at_the_end <- list(markdown = "[t](t)", tables = list(list(id = "t", content = "T")))
  expect_equal(page_markdown(at_the_end), "T")
})

test_that("a document without text or pages works", {
  empty <- resp_ocr(json(list(pages = list(), model = "m", usage_info = list(pages_processed = 0))))
  expect_equal(nrow(ocr_pages(empty)), 0)
  expect_equal(ocr_markdown(empty), "")
  expect_equal(nrow(ocr_save_images(empty, withr::local_tempdir())), 0)
  expect_output(print(empty), "0 pages")
})

test_that("print() is compact", {
  out <- capture.output(print(ocr_result()))
  expect_length(out, 3)
  expect_match(out[[2]], "2 pages, 1 figure, ")
})

test_that("ocr_save_images() saves the figures", {
  dir <- file.path(withr::local_tempdir(), "figures")
  out <- ocr_save_images(ocr_result(), dir)
  expect_equal(out$page, 2)
  expect_equal(readBin(out$path, "raw", 4), as.raw(c(0x89, 0x50, 0x4e, 0x47)))
  expect_error(ocr_save_images(ocr_result(), dir), "already exists")
  expect_no_error(ocr_save_images(ocr_result(), dir, overwrite = TRUE))
})

test_that("ocr_save_images() stays in the directory", {
  doc <- ocr_result()
  doc$pages[[2]]$images[[1]]$id <- "../../evil.png"
  dir <- withr::local_tempdir()
  expect_equal(ocr_save_images(doc, dir)$path, file.path(dir, "evil.png"))
})

test_that("figures that were not requested are a clear error", {
  expect_error(
    ocr_save_images(ocr_result(image = NULL), tempdir()),
    "include_image_base64", class = "gagnant_error_no_images"
  )
})

test_that("only OCR results are accepted", {
  expect_error(ocr_pages("a.pdf"), "must be a result of")
})

test_that("ocr_markdown() can mark the pages", {
  text <- ocr_markdown(ocr_result(), page_markers = TRUE)
  expect_match(text, "^<page number=\"1\">\n# Title")
  expect_match(text, "</page>\n\n<page number=\"2\">\nBefore", fixed = TRUE)
  expect_error(ocr_markdown(ocr_result(), page_markers = NA), "page_markers")

  empty <- resp_ocr(json(list(pages = list(), model = "m")))
  expect_equal(ocr_markdown(empty, page_markers = TRUE), "")
})
