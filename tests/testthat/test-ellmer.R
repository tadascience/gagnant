test_that("as_content() gives text with page markers", {
  skip_if_not_installed("ellmer")
  content <- as_content(ocr_result())
  expect_true(S7::S7_inherits(content, ellmer::ContentText))
  expect_match(content@text, "<document source=\"a.pdf\">", fixed = TRUE)
  expect_match(content@text, "<page number=\"2\">\nBefore", fixed = TRUE)
})

test_that("as_contents() adds the figures after their page", {
  skip_if_not_installed("ellmer")
  contents <- as_contents(ocr_result())
  is_image <- vapply(contents, S7::S7_inherits, NA, class = ellmer::ContentImageInline)
  expect_equal(which(is_image), 5)
  expect_equal(contents[[5]]@type, "image/png")
  expect_equal(contents[[5]]@data, "iVBORw0KGgo=")
  expect_match(contents[[4]]@text, "img-0.png, page 2")
  expect_error(as_contents(ocr_result(image = NULL)), class = "gagnant_error_no_images")
})

test_that("an ellmer chat sends the document", {
  skip_if_not_installed("ellmer")
  local_api(
    json(list(choices = list(list(message = list(role = "assistant", content = "Fine")))))
  ) -> log
  chat <- ellmer::chat_mistral(model = "m", echo = "none", credentials = function() "not-a-real-key")
  chat$chat("Hello", !!!as_contents(ocr_result()))
  expect_match(req_body(log$requests[[1]]), "First page", fixed = TRUE)
  expect_match(req_body(log$requests[[1]]), "data:image/png;base64,iVBORw0KGgo=", fixed = TRUE)
})
