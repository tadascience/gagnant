transcription_body <- function(...) {
  list(
    model = "m", text = "Hello. Caf\u00e9?", language = "en",
    segments = list(
      list(type = "transcription_segment", text = "Hello.", start = 0, end = 1.6, speaker_id = "speaker_1"),
      list(type = "transcription_segment", text = " Caf\u00e9?", start = 2, end = 3.5, speaker_id = NULL)
    ),
    usage = list(prompt_audio_seconds = 4), new_field = "kept", ...
  )
}
fields <- function(log, i = 1) log$requests[[i]]$body$data
local_audio <- function(env = parent.frame()) {
  path <- withr::local_tempfile(fileext = ".wav", .local_envir = env)
  writeBin(charToRaw("RIFF"), path)
  path
}

test_that("transcribe() sends a local file, a URL or a file object", {
  log <- local_api(json(transcription_body()), json(transcription_body()), json(transcription_body()))
  path <- local_audio()
  x <- transcribe(path)
  expect_equal(sent(log), "POST /v1/audio/transcriptions")
  expect_s3_class(fields(log)$file, "form_file")
  expect_equal(fields(log)[-1], list(model = "voxtral-mini-transcribe-3"))
  expect_equal(transcription_text(x), "Hello. Caf\u00e9?")
  expect_equal(x$new_field, "kept")
  expect_output(print(x), "4 seconds, 2 segments, en")

  transcribe("https://a.test/x.mp3")
  expect_equal(fields(log, 2)$file_url, "https://a.test/x.mp3")
  transcribe(new_file(file_body()))
  expect_equal(fields(log, 3)$file_id, "file-1")
})

test_that("segments are a tibble", {
  local_api(json(transcription_body()), json(list(text = "Hi", segments = list())))
  expect_equal(transcription_segments(transcribe("https://a.test/x.mp3")), tibble::tibble(
    start = c(0, 2), end = c(1.6, 3.5), speaker = c("speaker_1", NA), text = c("Hello.", "Caf\u00e9?")
  ))
  none <- transcription_segments(transcribe("https://a.test/x.mp3"))
  expect_equal(dim(none), c(0, 4))
  expect_type(none$start, "double")
})

test_that("the fields of the form are text, and repeated for several values", {
  log <- local_api(json(transcription_body()), json(transcription_body()))
  transcribe(
    "https://a.test/x.mp3", language = "fr", timestamps = TRUE, context_bias = c("Ada", "Alder Creek"),
    options = list(temperature = 0.2, languages = c("en", "fr"))
  )
  expect_equal(fields(log), list(
    file_url = "https://a.test/x.mp3", model = "voxtral-mini-transcribe-3", language = "fr", timestamp_granularities = "segment",
    context_bias = "Ada", context_bias = "Alder Creek", temperature = "0.2", languages = "en", languages = "fr"
  ))
  transcribe("https://a.test/x.mp3", speaker_references = c(Ada = local_audio()))
  expect_equal(fields(log, 2)[-(1:2)], list(
    timestamp_granularities = "segment", diarize = "true", "speaker_references[Ada]" = "UklGRg=="
  ))
})

test_that("transcribe() streams", {
  delta <- function(text) list(type = "transcription.text.delta", text = text)
  log <- local_stream(
    list(type = "transcription.language", audio_language = "en"), delta("Hello."), delta(" Caf\u00e9?"),
    transcription_body(type = "transcription.done"), done = FALSE
  )
  seen <- character()
  x <- transcribe("https://a.test/x.mp3", stream = function(text) seen <<- c(seen, text))
  expect_equal(seen, c("Hello.", " Caf\u00e9?"))
  expect_equal(log$req$body$data$stream, "true")
  expect_equal(nrow(transcription_segments(x)), 2)
  expect_null(x$type)

  segment <- function(text) list(type = "transcription.segment", text = text, start = 0, end = 1)
  local_stream(segment("Hello."), segment(" Caf\u00e9?"), transcription_body(type = "transcription.done"), done = FALSE)
  seen <- character()
  transcribe("https://a.test/x.mp3", timestamps = TRUE, stream = function(text) seen <<- c(seen, text))
  expect_equal(seen, c("Hello.", " Caf\u00e9?"))

  local_stream(delta("Hel"), done = FALSE)
  expect_output(
    expect_warning(x <- transcribe("https://a.test/x.mp3", stream = TRUE), class = "gagnant_warning_incomplete"),
    "Hel"
  )
  expect_equal(transcription_text(x), "Hel")
})

test_that("errors of the API, and mistakes", {
  local_api(json(list(detail = "Invalid language alpha2 code"), 422))
  url <- "https://a.test/x.mp3"
  expect_error(transcribe(url, language = "zz"), "alpha2", class = "gagnant_error_http_422")
  expect_error(transcribe("nope.wav"), class = "gagnant_error_file_not_found")
  expect_error(transcribe(1), "audio")
  expect_error(transcribe(url, context_bias = 1), "context_bias")
  expect_error(transcribe(url, speaker_references = "a.wav"), "named")
  expect_error(transcribe(url, options = list(diarize = TRUE)), "cannot set")
  expect_error(transcription_text("a"), "transcribe")
})
