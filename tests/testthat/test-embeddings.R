embed_body <- function(..., index = seq_along(list(...)) - 1) {
  list(object = "list", model = "m", data = Map(function(x, i) list(object = "embedding", embedding = x, index = i), list(...), index))
}

test_that("embeddings() gives one row per text, in order", {
  log <- local_api(json(embed_body(c(3, 4), c(1, 2), index = c(1, 0))))
  x <- embeddings(c(a = "One", b = "Two"), dimension = 2)
  expect_equal(x, rbind(a = c(1, 2), b = c(3, 4)))
  expect_equal(log$requests[[1]]$body$data, list(model = "mistral-embed", input = list("One", "Two"), output_dimension = 2))
  expect_equal(sent(log), "POST /v1/embeddings")
})

test_that("a single text is sent as an array, and gives a matrix", {
  log <- local_api(json(embed_body(c(1, 2))))
  expect_equal(embeddings("One", options = list(metadata = list(a = 1))), rbind(c(1, 2)))
  expect_match(req_body(log$requests[[1]]), '"input":["One"]', fixed = TRUE)
})

test_that("long inputs are split, and put back together", {
  text <- c(strrep("a", 30000), strrep("b", 30000), "c")
  log <- local_api(json(embed_body(1:2)), json(embed_body(3:4, 5:6)))
  expect_equal(embeddings(text), rbind(c(1, 2), c(3, 4), c(5, 6)))
  expect_length(log$requests, 2)

  expect_equal(lengths(split_texts(rep("a", 300))), c(128, 128, 44))
  expect_equal(lengths(split_texts(c("a", strrep("b", 50000), "c"))), c(1, 1, 1))
  expect_equal(unlist(split_texts(letters, max_texts = 5)), letters)
  expect_equal(lengths(split_texts(rep("\u00e9", 4), max_bytes = 4)), c(2, 2))
})

test_that("errors are reported", {
  log <- local_api(json(list(message = "Too long"), 400), json(embed_body(1:2)))
  expect_error(embeddings("a"), "Too long", class = "gagnant_error_http_400")
  expect_error(embeddings(c("a", "b")), "1 embedding for 2 texts")
  expect_error(embeddings(1), "character vector")
  expect_error(embeddings(character()), "character vector")
  expect_error(embeddings(c("a", NA, "")), "positions 2 and 3")
  expect_error(embeddings("a", dimension = 0), "dimension")
  expect_error(embeddings("a", options = list(input = "b")), "use the arguments")
  expect_length(log$requests, 2)
})
