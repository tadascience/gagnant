#' Send many requests at once, for half the price
#'
#' @description
#' A batch is a set of requests that Mistral processes when it has time, usually
#' within minutes, and in 24 hours at most by default. According to Mistral, it
#' costs half the price.
#'
#' * `batch_chat()` asks many prompts, as [chat_complete()] does for one.
#' * `batch_ocr()` reads many documents, as [ocr()] does for one.
#' * `batch_create()` is for the other endpoints.
#' * `batch_wait()` waits until a job is finished.
#' * `batch_results()` gives the results, in the order of the inputs.
#' * `batch_list()` lists the jobs, and `batch_get()` retrieves one with its
#'   current status.
#' * `batch_cancel()` stops a job. What is already processed is paid for.
#' * `batch_delete()` deletes a job, with its requests and its results.
#'
#' @section In another session:
#' Everything is at Mistral, so R does not have to stay open. Later, find the job
#' with `batch_list()`, or with its identifier:
#'
#' ```r
#' batch_results("7a1b...")
#' ```
#'
#' @section What Mistral keeps:
#' The requests, with the content of the documents, and the results stay on
#' Mistral's servers. Delete them with `batch_delete()` when you have the results.
#'
#' @param prompts The prompts: a character vector, or a list. An element of a list
#'   can itself be a list, with a prompt and its own context, such as
#'   `list(doc, "What is the title?")`. Names identify the results.
#' @param documents The documents: a character vector of paths and URLs, a folder,
#'   or a list that can also have files from [file_upload()]. Local documents are
#'   sent inside of the batch. Names identify the results.
#' @param requests A list with the body of each request, in the format of the
#'   endpoint. Names identify the results.
#' @param endpoint The endpoint, such as `"/v1/embeddings"` or `"/v1/moderations"`.
#' @param ... <[`dynamic-dots`][rlang::dyn-dots]> For `batch_chat()`, context for
#'   all the prompts, as in [chat_complete()]. For `batch_ocr()`, other arguments
#'   of [ocr()], such as `pages`.
#' @param timeout_hours Number of hours after which Mistral stops the job.
#' @param job A job, from one of these functions or from the `job` column of
#'   `batch_list()`. The identifier of a job also works.
#' @param timeout Maximum time to wait, in seconds. The job continues after that.
#' @param interval Time between two checks, in seconds.
#' @param max Maximum number of jobs to list.
#' @inheritParams chat_complete
#'
#' @return
#' * `batch_chat()`, `batch_ocr()`, `batch_create()`, `batch_get()`,
#'   `batch_cancel()` and `batch_wait()`: a `gagnant_batch` object, a list with the
#'   fields that the API returned. `batch_wait()` returns it invisibly, with a
#'   warning if the job did not succeed.
#' * `batch_results()`: a tibble with one row per request, and the columns `id`,
#'   `result` and `error`. `result` is a list-column with the same objects as from
#'   [chat_complete()], [ocr()], [embeddings()] or [transcribe()], and lists for
#'   other endpoints.
#'   When a request failed, `result` is `NULL` and `error` says why.
#' * `batch_list()`: a tibble with one row per job. The `job` column holds the
#'   objects.
#' * `batch_delete()`: `NULL`, invisibly.
#'
#' @name batch
#' @examples
#' \dontrun{
#' job <- batch_chat(
#'   c(lyon = "Describe Lyon.", nantes = "Describe Nantes."),
#'   system = "Answer in one sentence."
#' )
#' batch_wait(job)
#' results <- batch_results(job)
#' chat_text(results$result[[1]])
#' batch_delete(job)
#'
#' # all the documents of a folder
#' job <- batch_ocr("reports")
#' batch_wait(job)
#' docs <- batch_results(job)
#' ocr_markdown(docs$result[[1]])
#' batch_delete(job)
#' }
NULL

#' @rdname batch
#' @export
batch_chat <- function(prompts, ...,
                       system = NULL,
                       schema = NULL,
                       model = "mistral-small-latest",
                       temperature = NULL,
                       max_tokens = NULL,
                       options = list(),
                       timeout_hours = 24) {
  if (!is.character(prompts) && !is_bare_list(prompts) || length(prompts) == 0) {
    cli::cli_abort("{.arg prompts} must be a character vector or a list, not {.obj_type_friendly {prompts}}.")
  }
  if (!is.null(system)) check_string(system)
  check_options(options)
  shared <- list2(...)
  fields <- c(
    compact(list(
      temperature = temperature, max_tokens = max_tokens,
      response_format = schema_format(schema, options)
    )),
    options
  )
  requests <- lapply(prompts, function(prompt) {
    input <- split_prompt(if (is_bare_list(prompt)) prompt else list(prompt))
    context <- chat_context(c(shared, input$context))
    c(list(messages = chat_messages(input$prompt, context, system = system)), fields)
  })
  create_job(requests, "/v1/chat/completions", model, timeout_hours)
}

#' @rdname batch
#' @export
batch_ocr <- function(documents, ..., model = "mistral-ocr-latest", timeout_hours = 24) {
  if (is_string(documents) && dir.exists(documents)) {
    dir <- documents
    documents <- list_documents(real_path(dir))
    if (length(documents) == 0) {
      cli::cli_abort("There are no documents in {.path {dir}}.")
    }
  }
  if (inherits(documents, "gagnant_file")) documents <- list(documents)
  if (!is.character(documents) && !is_bare_list(documents) || length(documents) == 0) {
    cli::cli_abort("{.arg documents} must be paths, URLs or files, not {.obj_type_friendly {documents}}.")
  }
  options <- ocr_batch_options(list2(...), model)

  local <- vapply(documents, function(x) is_string(x) && !is_url(x), NA)
  for (path in documents[local]) check_file_exists(path, arg = "documents")
  labels <- vapply(documents, function(x) {
    if (inherits(x, "gagnant_file")) x$filename %||% x$id else if (is_url(x)) url_name(x) else basename(x)
  }, "")
  if (is.null(names(documents))) names(documents) <- make.unique(unname(labels), sep = "-")

  requests <- lapply(documents, function(x) c(list(document = ocr_batch_chunk(x)), options))
  create_job(requests, "/v1/ocr", model, timeout_hours)
}

# The defaults of ocr(), with what the user changes.
ocr_batch_options <- function(dots, model, error_call = caller_env()) {
  defaults <- lapply(formals(ocr)[-(1:2)], eval, envir = baseenv())
  allowed <- setdiff(names(defaults), c("model", "keep"))
  if (length(dots) && (!is_named(dots) || !all(names(dots) %in% allowed))) {
    cli::cli_abort("Arguments in {.arg ...} must be arguments of {.fn ocr}, other than {.arg keep}.", call = error_call)
  }
  defaults[names(dots)] <- dots
  defaults$model <- model
  options <- ocr_options(defaults[names(defaults) != "keep"], error_call = error_call)
  options[names(options) != "model"]
}

ocr_batch_chunk <- function(x, error_call = caller_env()) {
  if (inherits(x, "gagnant_file")) {
    return(ocr_file_chunk(x))
  }
  if (!is_string(x)) {
    cli::cli_abort("{.arg documents} must be paths, URLs or files, not {.obj_type_friendly {x}}.", call = error_call)
  }
  if (is_url(x)) {
    return(ocr_url_chunk(x))
  }
  ocr_data_chunk(x, error_call = error_call)
}

mime_type <- function(path) {
  office <- "application/vnd.openxmlformats-officedocument."
  extension <- tolower(sub("^.*[.]", "", basename(path)))
  switch(
    extension,
    pdf = "application/pdf",
    docx = paste0(office, "wordprocessingml.document"),
    pptx = paste0(office, "presentationml.presentation"),
    xlsx = paste0(office, "spreadsheetml.sheet"),
    ppt = "application/vnd.ms-powerpoint",
    odt = "application/vnd.oasis.opendocument.text",
    csv = "text/csv", md = "text/markdown", txt = "text/plain",
    jpg = , jpeg = "image/jpeg", tif = , tiff = "image/tiff",
    png = , avif = , gif = , heic = , heif = , bmp = , webp = paste0("image/", extension),
    "application/octet-stream"
  )
}

#' @rdname batch
#' @export
batch_create <- function(requests, endpoint, model, timeout_hours = 24) {
  ok <- is_bare_list(requests) && length(requests) > 0 && all(vapply(requests, function(x) is_bare_list(x) && is_named(x), NA))
  if (!ok) {
    cli::cli_abort("{.arg requests} must be a list, with a named list for each request.")
  }
  check_string(endpoint)
  create_job(requests, endpoint, model, timeout_hours)
}

# The requests are uploaded as a file, rather than sent with the job, so that
# batch_results() can read them again: they have the order and the messages.
create_job <- function(requests, endpoint, model, timeout_hours, error_call = caller_env()) {
  check_string(model, error_call = error_call)
  if (!is_scalar_integerish(timeout_hours, finite = TRUE) || timeout_hours < 1) {
    cli::cli_abort("{.arg timeout_hours} must be a whole number, at least 1.", call = error_call)
  }
  ids <- names(requests) %||% as.character(seq_along(requests))
  ids[!nzchar(ids)] <- as.character(seq_along(requests))[!nzchar(ids)]
  if (anyDuplicated(ids)) {
    cli::cli_abort("The names must be unique: {.val {unique(ids[duplicated(ids)])}} {?is/are} repeated.", call = error_call)
  }

  dir <- tempfile("gagnant")
  dir.create(dir)
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  path <- file.path(dir, "batch.jsonl")
  write_jsonl(Map(function(id, body) list(custom_id = id, body = body), ids, requests), path)

  file <- resp_file(perform(req_file_upload(path, purpose = "batch"), error_call = error_call))
  created <- FALSE
  on.exit(if (!created) delete_uploaded(file), add = TRUE)
  req <- httr2::req_body_json(
    req_gagnant("v1", "batch", "jobs", repeatable = FALSE, error_call = error_call),
    list(input_files = list(file$id), endpoint = endpoint, model = model, timeout_hours = timeout_hours)
  )
  job <- resp_batch(perform(req, error_call = error_call))
  created <- TRUE
  job
}

write_jsonl <- function(x, path) {
  lines <- vapply(x, function(line) {
    enc2utf8(as.character(jsonlite::toJSON(line, auto_unbox = TRUE, null = "null", digits = NA)))
  }, "")
  con <- file(path, "wb")
  on.exit(close(con))
  writeLines(lines, con, useBytes = TRUE)
}

read_jsonl <- function(file) {
  path <- tempfile()
  on.exit(unlink(path))
  file_download(file, path)
  lines <- readLines(path, warn = FALSE, encoding = "UTF-8")
  lapply(lines[nzchar(lines)], jsonlite::parse_json)
}

# Jobs -------------------------------------------------------------------------

req_batch <- function(job, ..., error_call = caller_env()) {
  req_gagnant("v1", "batch", "jobs", batch_id(job, error_call = error_call), ..., error_call = error_call)
}

resp_batch <- function(resp) {
  new_batch(httr2::resp_body_json(resp))
}

new_batch <- function(x) {
  structure(x, class = "gagnant_batch")
}

batch_id <- function(job, error_call = caller_env()) {
  if (inherits(job, "gagnant_batch")) job <- job[["id"]]
  if (!is_string(job) || is.na(job) || !nzchar(job)) {
    cli::cli_abort(
      "{.arg job} must be a job from {.fn batch_chat} or {.fn batch_ocr}, or its identifier, not {.obj_type_friendly {job}}.",
      call = error_call
    )
  }
  job
}

is_finished <- function(job) {
  !job$status %in% c("QUEUED", "RUNNING", "CANCELLATION_REQUESTED")
}

#' @rdname batch
#' @export
batch_get <- function(job) {
  resp_batch(perform(req_batch(job)))
}

#' @rdname batch
#' @export
batch_wait <- function(job, timeout = Inf, interval = 5) {
  check_seconds(timeout)
  check_seconds(interval)
  start <- Sys.time()
  bar <- NULL

  repeat {
    job <- batch_get(job)
    if (is_finished(job)) break
    if (as.numeric(Sys.time() - start, units = "secs") >= timeout) {
      cli::cli_abort(
        c(
          "The job is not finished after {timeout} second{?s}: {job$completed_requests} of {job$total_requests} requests are done.",
          i = "It continues at Mistral. Its identifier is {.val {job$id}}."
        ),
        class = c("gagnant_error_timeout", "gagnant_error")
      )
    }
    if (is.null(bar)) bar <- cli::cli_progress_bar("Processing requests", total = job$total_requests)
    # a bar that reaches the total is closed, but the job can still be running
    done <- max(0, min(job$completed_requests, job$total_requests - 1))
    cli::cli_progress_update(set = done, total = job$total_requests, id = bar)
    Sys.sleep(interval)
  }

  if (!identical(job$status, "SUCCESS") || isTRUE(job$failed_requests > 0)) {
    reasons <- unlist(lapply(job$errors, `[[`, "message"))
    cli::cli_warn(
      c(
        "The job ended with the status {.val {job$status}}, and {job$failed_requests} of {job$total_requests} requests failed.",
        x = if (length(reasons)) "{reasons}"
      ),
      class = "gagnant_warning_batch_failed"
    )
  }
  invisible(job)
}

#' @rdname batch
#' @export
batch_results <- function(job) {
  job <- batch_get(job)
  if (!is_finished(job)) {
    cli::cli_abort(
      "The job is not finished: its status is {.val {job$status}}. Use {.fn batch_wait}.",
      class = c("gagnant_error_not_finished", "gagnant_error")
    )
  }

  requests <- unlist(lapply(job$input_files, read_jsonl), recursive = FALSE)
  files <- c(job$output_file, job$error_file)
  answers <- unlist(lapply(files, read_jsonl), recursive = FALSE) %||% list()
  ids <- field(requests, "custom_id")
  answers <- answers[match(ids, field(answers, "custom_id"))]

  errors <- vapply(answers, answer_error, "", status = job$status)
  results <- lapply(seq_along(requests), function(i) {
    if (is.na(errors[[i]])) batch_result(answers[[i]]$response$body, requests[[i]], job$endpoint)
  })
  tibble(id = ids, result = results, error = errors)
}

answer_error <- function(answer, status) {
  if (is.null(answer)) {
    return(paste0("There is no answer. The status of the job is ", status, "."))
  }
  code <- answer$response$status_code %||% 200
  if (is.null(answer$error) && code < 400) {
    return(NA_character_)
  }
  body <- answer$response$body
  message <- format_error_message(answer$error)
  if (is.null(message) && is.list(body)) {
    message <- format_error_message(body[["message"]] %||% body[["detail"]] %||% body[["error"]])
  }
  message <- message %||% (if (is_string(body)) body) %||% paste("HTTP", code)
  # the error of the endpoint can be JSON in a string
  if (startsWith(message, "{")) {
    parsed <- tryCatch(jsonlite::parse_json(message), error = function(cnd) NULL)
    message <- format_error_message(parsed) %||% message
  }
  message
}

# The same objects as without a batch.
batch_result <- function(body, request, endpoint) {
  switch(
    sub("^/", "", endpoint),
    "v1/chat/completions" = new_chat(
      body,
      messages = request$body$messages,
      schema = request$body$response_format$json_schema$schema
    ),
    "v1/ocr" = structure(body, source = request$custom_id, class = "gagnant_ocr"),
    "v1/embeddings" = embedding_matrix(body$data),
    "v1/audio/transcriptions" = new_transcription(body),
    body
  )
}

#' @rdname batch
#' @export
batch_list <- function(max = Inf) {
  check_max(max)
  page_size <- min(100, ceiling(max))
  jobs <- list()
  page <- 0
  repeat {
    req <- req_query(req_gagnant("v1", "batch", "jobs"), page = page, page_size = page_size)
    body <- httr2::resp_body_json(perform(req))
    jobs <- c(jobs, body$data)
    page <- page + 1
    if (length(body$data) == 0 || length(jobs) >= min(max, body$total %||% Inf)) break
  }

  jobs <- utils::head(jobs, max)
  tibble(
    id = field(jobs, "id"),
    endpoint = field(jobs, "endpoint"),
    model = field(jobs, "model"),
    status = field(jobs, "status"),
    requests = field(jobs, "total_requests", integer()),
    failed = field(jobs, "failed_requests", integer()),
    created_at = as_time(field(jobs, "created_at", double())),
    job = lapply(jobs, new_batch)
  )
}

#' @rdname batch
#' @export
batch_cancel <- function(job) {
  resp_batch(perform(httr2::req_method(req_batch(job, "cancel"), "POST")))
}

#' @rdname batch
#' @export
batch_delete <- function(job) {
  job <- batch_get(job)
  if (!is_finished(job)) {
    cli::cli_abort("The job is not finished: stop it first with {.fn batch_cancel}.")
  }
  # the files first: without the job, they are hard to find
  for (file in c(unlist(job$input_files), job$output_file, job$error_file)) {
    tryCatch(file_delete(file), gagnant_error_http_404 = function(cnd) NULL)
  }
  perform(httr2::req_method(req_batch(job), "DELETE"))
  invisible(NULL)
}

#' @export
print.gagnant_batch <- function(x, ...) {
  cat("<gagnant_batch> ", x$endpoint, "\n", sep = "")
  cat("id:       ", x$id, "\n", sep = "")
  cat("status:   ", x$status, "\n", sep = "")
  cat("requests: ", x$completed_requests, " of ", x$total_requests, " done", sep = "")
  if (isTRUE(x$failed_requests > 0)) cat(", ", x$failed_requests, " failed", sep = "")
  cat("\n")
  invisible(x)
}
