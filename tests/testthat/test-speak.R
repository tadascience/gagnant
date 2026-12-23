test_that("speak() saves the audio, in the format of the extension", {
  log <- local_api(json(list(audio_data = "SUQzAA==")), json(list(audio_data = "UklGRg==")))
  path <- withr::local_tempfile(fileext = ".mp3")
  out <- withVisible(speak("Hello", path, "gb_jane_neutral"))
  expect_equal(out, list(value = path, visible = FALSE))
  expect_equal(readBin(path, "raw", 10), as.raw(c(0x49, 0x44, 0x33, 0x00)))
  expect_equal(sent(log), "POST /v1/audio/speech")
  expect_equal(log$requests[[1]]$body$data, list(
    input = "Hello", model = "voxtral-mini-tts-3", voice_id = "gb_jane_neutral", response_format = "mp3"
  ))

  wav <- withr::local_tempfile(fileext = ".WAV")
  speak("Bonjour", wav, "v", language = "fr", options = list(watermarking = TRUE))
  body <- log$requests[[2]]$body$data
  expect_equal(body[c("language", "response_format", "watermarking")], list(language = "fr", response_format = "wav", watermarking = TRUE))
})

test_that("speak() finds mistakes before it sends anything", {
  local_api()
  path <- withr::local_tempfile(fileext = ".mp3", lines = "mine")
  expect_error(speak("Hello", path, "v"), "already exist")
  expect_equal(readLines(path), "mine")
  expect_error(speak("Hello", "a.txt", "v"), "extension")
  expect_error(speak("Hello", file.path(tempdir(), "nope", "a.mp3"), "v"), "no folder")
  expect_error(speak(c("a", "b"), "a.mp3", "v"), "text")
  expect_error(speak("a", "a.mp3", "v", options = list(stream = TRUE)), "cannot set")
})

test_that("an API error does not create a file", {
  local_api(json(list(message = "Unknown voice"), 404))
  path <- withr::local_tempfile(fileext = ".mp3")
  expect_error(speak("Hello", path, "v"), "Unknown voice", class = "gagnant_error_http_404")
  expect_false(file.exists(path))
})

test_that("voices() follows the pages", {
  voice <- function(slug, ...) list(id = paste0("id-", slug), slug = slug, name = "Jane", type = "preset", languages = list("en", "fr"), ...)
  log <- local_api(
    json(list(data = list(voice("a", gender = "female")), next_page_token = "t=2")),
    json(list(data = list(voice("b")), next_page_token = NULL)),
    json(list(data = list()))
  )
  out <- voices(language = c("en", "fr"))
  expect_equal(out$slug, c("a", "b"))
  expect_equal(out$gender, c("female", NA))
  expect_equal(out$languages[[1]], c("en", "fr"))
  expect_equal(sent(log), c(
    "GET /v2/audio/voices?page_size=100&type=all&language=en&language=fr",
    "GET /v2/audio/voices?page_size=100&page_token=t%3D2&type=all&language=en&language=fr"
  ))
  expect_equal(dim(voices(type = "custom")), c(0, 7))
  expect_error(voices(language = 1), "language")
})
