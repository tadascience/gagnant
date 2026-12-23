# The questions of vignettes/articles/ask-documents.Rmd. Run by hand: it costs about
# a dollar, uploads the documents, and needs MISTRAL_API_KEY.
#
# Usage: Rscript data-raw/article/ask-documents.R . <folder of PDFs> <results folder>
#
# This is what ran on 23 December 2026, in three parts: a reply that could not be read,
# then the rate limit, had stopped it. The first four questions had max_tokens = 1500.
# Each step is saved, and is not run again. `dry` needs a file of mocked answers, which is not here.
args <- commandArgs(TRUE); dry <- identical(args[4], "dry")
devtools::load_all(args[1], quiet = TRUE)
dir <- normalizePath(args[2]); out <- args[3]; dir.create(out, showWarnings = FALSE, recursive = TRUE)
if (dry) source(file.path(dirname(dir), "mock.R"))
max_rounds <- 8

step <- function(name, code) {
  path <- file.path(out, paste0(name, ".rds"))
  if (file.exists(path)) return(readRDS(path))
  start <- Sys.time()
  value <- force(code)
  value <- list(value = value, seconds = as.numeric(Sys.time() - start, units = "secs"))
  saveRDS(value, path); cat(sprintf("%-22s %5.1f s\n", name, value$seconds)); value
}

questions <- c(
  one = "What was the weight of the heaviest emperor penguin that the people of the ship Terror killed?",
  several = "Which penguin species declined the most at Signy Island? For this species, what do the other documents say about the difference in size between males and females, and about whether it eats more krill or more fish than the gentoo penguin?",
  none = "What was the mean weight of the emperor penguins at Signy Island in 2015/16?"
)
system <- paste(
  "Answer from the documents only. If they do not have the answer, set `found` to false and say so in `answer`.",
  "Support the answer with short quotes, copied exactly from the documents, with the document and its page."
)
schema <- r"({
  "type": "object",
  "properties": {
    "found": {"type": "boolean"},
    "answer": {"type": "string"},
    "quotes": {"type": "array", "items": {
      "type": "object",
      "properties": {"document": {"type": "string"}, "page": {"type": "integer"}, "quote": {"type": "string"}},
      "required": ["document", "page", "quote"], "additionalProperties": false
    }}
  },
  "required": ["found", "answer", "quotes"], "additionalProperties": false
})"
ask <- list(system = system, schema = schema, temperature = 0, max_tokens = 4000)
# A reply that cannot be read is a result too: its text is kept.
parse <- function(reply) tryCatch(chat_data(reply), error = function(cnd) paste("NOT READABLE:", conditionMessage(cnd), chat_text(reply)))
keep <- function(name, x) saveRDS(x, file.path(out, paste0("raw-", name, format(Sys.time(), "-%H%M%S"), ".rds")))
total <- function(replies) colSums(do.call(rbind, lapply(replies, function(x) as.matrix(chat_usage(x)[-1]))), na.rm = TRUE)

files <- list.files(dir, "[.]pdf$", full.names = TRUE)
docs <- step("ocr", lapply(set_names(files, basename(files)), ocr))

for (q in names(questions)) step(paste0("context-", q), {
  reply <- do.call(chat_complete, c(unname(docs$value), list(questions[[q]]), ask))
  keep(paste0("context-", q), reply)
  list(data = parse(reply), usage = total(list(reply)), rounds = 1)
})

reader <- NULL
pause <- function() if (!dry) Sys.sleep(65) # the rate limit is per minute
# The run was interrupted twice. To not pay again for OCR, what is left reuses it:
# its time does not include OCR.
reuse_ocr <- function() {
  ns <- asNamespace("gagnant"); unlockBinding("ocr", ns)
  assign("ocr", function(document, ...) { cat("reused OCR of", basename(document), "\n"); docs$value[[basename(document)]] }, envir = ns)
}
for (q in names(questions)) step(paste0("tool-", q), {
  if (q == "none") { reuse_ocr(); pause() }
  # a new tool each time: what one question reads must not help the next one
  reader <- tool_ocr(dir)
  replies <- list(do.call(chat_complete, c(list(questions[[q]]), ask, list(tools = list(reader)))))
  while (nrow(chat_tool_calls(replies[[length(replies)]])) > 0 && length(replies) < max_rounds) {
    results <- chat_tool_results(replies[[length(replies)]], list(reader))
    replies <- c(replies, list(do.call(chat_complete, c(list(results), ask[-1], list(tools = list(reader))))))
  }
  keep(paste0("tool-", q), replies)
  last <- replies[[length(replies)]]
  calls <- do.call(rbind, lapply(replies, chat_tool_calls))
  finished <- nrow(chat_tool_calls(last)) == 0
  list(data = if (finished) parse(last), usage = total(replies), rounds = length(replies), calls = calls)
})

# The library only exists during this step, and is deleted even after an error.
library_answers <- step("library", {
  pause()
  shelf <- library_create("gagnant article")
  saveRDS(shelf$id, file.path(out, "library-id.rds"))
  conversations <- list()
  tryCatch({
    start <- Sys.time()
    library_upload(shelf, files); library_wait(shelf)
    indexing <- as.numeric(Sys.time() - start, units = "secs")
    answers <- list()
    for (q in names(questions)) {
      pause()
      t0 <- Sys.time()
      reply <- tryCatch(
        do.call(conversation_start, c(list(questions[[q]]), ask, list(library = shelf))),
        gagnant_error = function(cnd) cnd
      )
      if (inherits(reply, "error")) { answers[[q]] <- list(error = conditionMessage(reply)); next }
      conversations <- c(conversations, list(reply)); keep(paste0("library-", q), reply)
      answers[[q]] <- list(
        data = parse(reply), usage = total(list(reply)),
        sources = chat_sources(reply), seconds = as.numeric(Sys.time() - t0, units = "secs")
      )
      saveRDS(answers, file.path(out, "library-partial.rds"))
    }
    list(answers = answers, indexing = indexing)
  }, finally = {
    for (x in conversations) tryCatch(conversation_delete(x), error = function(e) cat("NOT DELETED: conversation", x$conversation_id, "\n"))
    tryCatch({ library_delete(shelf); cat("library deleted\n") }, error = function(e) cat("NOT DELETED: library", shelf$id, conditionMessage(e), "\n"))
  })
})

# Are the quotes in the documents? Ignore spaces, Markdown and typographic quotes.
flat <- function(x) gsub("[^[:alnum:]]", "", tolower(paste(x, collapse = "")))
text <- flat(vapply(docs$value, ocr_markdown, ""))
summary <- do.call(rbind, lapply(c("context", "tool", "library"), function(route) do.call(rbind, lapply(names(questions), function(q) {
  x <- if (route == "library") library_answers$value$answers[[q]] else readRDS(file.path(out, paste0(route, "-", q, ".rds")))$value
  secs <- if (route == "library") x$seconds else readRDS(file.path(out, paste0(route, "-", q, ".rds")))$seconds
  data <- if (is.list(x$data)) x$data
  cited <- data$quotes$quote
  tibble(route, question = q, found = data$found %||% NA, quotes = length(cited),
    verbatim = sum(vapply(cited, function(s) nzchar(flat(s)) && grepl(flat(s), text, fixed = TRUE), NA)),
    tokens = x$usage[["total_tokens"]] %||% NA, connector = x$usage[["connector_tokens"]] %||% NA, rounds = x$rounds %||% NA,
    seconds = round(secs %||% NA, 1), answer = data$answer %||% x$error %||% NA)
}))))
saveRDS(summary, file.path(out, "summary.rds")); options(width = 160); print(summary[-10]); cat("\n"); cat(paste0(summary$route, "/", summary$question, ": ", summary$answer), sep = "\n")

# Afterwards: the answers of tool_ocr() as data, from the same results, without tools.
for (q in c("none", "several")) step(paste0("final-tool-", q), {
  pause()
  replies <- readRDS(list.files(out, paste0("^raw-tool-", q), full.names = TRUE)[[1]])
  messages <- attr(replies[[length(replies)]], "messages")
  options <- list(temperature = 0, max_tokens = 4000, response_format = schema_format(schema, list()))
  resp_chat(perform(req_chat(messages, "mistral-small-latest", options)), messages, schema)
})
