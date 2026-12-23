index_body <- function(status = "ready", ...) {
  list(
    id = "i1", name = "docs", status = status, created_at = "2026-12-23T10:00:00Z",
    config = list(embedding = list(type = "mistral", name = "mistral-embed", dimensions = 2)), ...
  )
}
vectors <- function(n) {
  json(list(model = "m", data = lapply(seq_len(n), function(i) list(index = i - 1, embedding = c(i, 0.5)))))
}
added <- function(n = 1) {
  json(list(accepted = 1, rejected = 0, results = list(list(status = "accepted", position = 0, document_id = "d1", chunk_count = n))))
}

test_that("index_create() waits until the index is ready", {
  local_mocked_bindings(Sys.sleep = function(...) NULL, .package = "base")
  log <- local_api(json(index_body("provisioning")), json(index_body("provisioning")), json(index_body()))
  index <- index_create("docs", fields = c(year = "int"))
  expect_s3_class(index, "gagnant_index")
  expect_equal(index$status, "ready")
  body <- log$requests[[1]]$body$data
  expect_equal(body$schema$document_fields, list(year = list(type = "int", indexed = TRUE)))
  expect_equal(names(body$schema$chunk_fields), "page")
  expect_equal(body$config$embedding$dimensions, 1024L)
  expect_equal(sent(log)[3], "GET /v1/context/search-indexes/docs")

  local_api(json(index_body("failed", status_message = "No space")))
  expect_error(index_create("docs"), "No space", class = "gagnant_error")
  log <- local_api(json(index_body("provisioning")))
  expect_error(index_create("docs", timeout = 0), class = "gagnant_error_timeout")
  expect_match(req_body(log$requests[[1]]), '"document_fields":{}', fixed = TRUE)
})

test_that("index_add() keeps the pages of a document", {
  log <- local_api(json(index_body()), vectors(2), added(2))
  out <- withVisible(index_add("docs", ocr_result(), fields = data.frame(year = 2014, topic = factor("size"), note = NA)))
  expect_false(out$visible)
  expect_equal(out$value, tibble::tibble(document = "a.pdf", document_id = "d1", passages = 2L))
  document <- log$requests[[3]]$body$data$documents[[1]]
  expect_equal(document$source_id, "a.pdf")
  expect_equal(document$year, 2014)
  expect_equal(document$topic, "size")
  expect_false("note" %in% names(document))
  expect_equal(vapply(document$chunks, `[[`, 0L, "page"), 1:2)
  expect_equal(document$chunks[[2]]$content_embedding, list(2, 0.5))
  expect_match(document$chunks[[1]]$content, "First page")
})

test_that("index_add() takes texts, and says when a document is refused", {
  refused <- json(list(results = list(list(status = "rejected", position = 0, errors = list(
    list(location = list("chunks", 0, "page"), type = "missing", message = "field is required")
  )))))
  log <- local_api(vectors(1), added(), vectors(1), refused)
  index <- new_object(index_body(), "gagnant_index")
  expect_error(index_add(index, c(a = "One", b = "Two")), "chunks/0/page: field is required", class = "gagnant_error_refused")
  expect_null(log$requests[[2]]$body$data$documents[[1]]$chunks[[1]]$page)
})

test_that("passages have a maximum size, and are the whole text", {
  text <- paste0(strrep("word ", 30), "\n\n", strrep("a", 260), " end. Next sentence here.")
  pages <- tibble::tibble(page = 1:2, text = c(text, "Caf\u00e9"))
  out <- cut_passages(pages, 200)
  expect_true(all(nchar(out$text) <= 200))
  expect_equal(paste(out$text[out$page == 1], collapse = ""), text)
  expect_match(out$text[[1]], "\n\n$")
  whole <- paste(pages$text, collapse = "\n\n")
  expect_equal(substring(whole, out$start + 1, out$end), out$text)
  expect_equal(nrow(cut_passages(tibble::tibble(page = 1L, text = " \n"), 200)), 0)
})

test_that("index_search() gives passages with their page", {
  hit <- function(page) list(score = 0.9, index_name = "docs", chunk = list(source_id = "a.pdf", document_id = "d1", content = "Krill", page = page))
  log <- local_api(json(list(hits = list(hit(3), hit(NULL)))), json(list(hits = list())), json(list(hits = list())))
  out <- index_search("docs", "What do they eat?", n = 5, filter = list(year = 2014, topic = c("a", "b")))
  expect_equal(out$page, c(3L, NA))
  expect_equal(out$text, c("Krill", "Krill"))
  sent <- log$requests[[1]]$body$data$retriever
  expect_equal(sent$type, "rrf")
  expect_equal(sent$retrievers[[1]]$query, "What do they eat")
  expect_equal(sent$filter, list(type = "and", matches = list(
    list(type = "equal", field = "year", value = 2014), list(type = "in", field = "topic", values = list("a", "b"))
  )))
  expect_equal(dim(index_search("docs", paste(1:30, collapse = " "), method = "words")), c(0, 6))
  expect_equal(log$requests[[2]]$body$data$retriever$query, paste(1:20, collapse = " "))
  range <- list(type = "range", field = "year", gte = 2014)
  index_search("docs", "x", method = "meaning", filter = range)
  expect_equal(log$requests[[3]]$body$data$retriever$filter, range)
})

test_that("indexes are listed, emptied and deleted", {
  log <- local_api(
    json(list(data = list(index_body()), next_page_token = NULL)),
    json(list(deleted = list("a"), missing = list("b"))), json(index_body("deleting"))
  )
  out <- index_list()
  expect_equal(out$name, "docs")
  expect_warning(index_remove(out$index[[1]], c("a", "b")), "not in the index")
  expect_equal(log$requests[[2]]$body$data, list(document_ids = list("a", "b")))
  expect_null(index_delete("docs"))
  expect_equal(sent(log)[3], "DELETE /v1/context/search-indexes/docs")
})

test_that("mistakes with an index", {
  local_api(json(list(detail = "Index limit"), 403))
  expect_error(index_create("docs"), "Index limit", class = "gagnant_error_http_403")
  index <- new_object(index_body(), "gagnant_index")
  expect_error(index_add(index, "text"), "own name")
  expect_error(index_add(index, c(a = " ")), "no text")
  expect_error(index_add(index, 1), "results of")
  expect_error(index_add(index, c(a = "x"), fields = data.frame(y = 1:2)), "one row per document")
  expect_error(index_search(index, "x", n = 101), "from 1 to 100")
  expect_error(index_search(index, "x", filter = "a"), "named list")
  expect_error(index_get(1), "index_create")
})
