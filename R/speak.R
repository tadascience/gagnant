#' Turn text into speech
#'
#' @description
#' * `speak()` reads a text aloud, and saves it in an audio file.
#' * `voices()` lists the voices.
#'
#' @section Say that it is synthetic:
#' Tell the people who listen that the voice is generated. With
#' `options = list(watermarking = TRUE)`, Mistral also marks the audio, in a way that
#' cannot be heard.
#'
#' @param text The text to read, as a string.
#' @param path The audio file to create. Its extension is the format: `.mp3`,
#'   `.wav`, `.flac`, `.opus`, or `.pcm`.
#' @param voice The voice: a `slug` or an `id` from `voices()`.
#' @param ... These dots are for future extensions and must be empty.
#' @param model The model.
#' @param language The language to speak, such as `"fr"`. By default, the model finds
#'   it from the text. For `voices()`, only list the voices for these languages.
#' @param overwrite Replace `path` if it exists?
#' @param options Other fields of the request, as a named list, such as
#'   `expressiveness`.
#' @param type Which voices to list: all of them, the ones that Mistral provides
#'   (`"preset"`), or yours (`"custom"`).
#' @param max Maximum number of voices to list.
#'
#' @return
#' * `speak()`: `path`, invisibly.
#' * `voices()`: a tibble with one row per voice. The `voice` column holds all the
#'   fields that the API returned.
#'
#' @export
#' @examplesIf FALSE
#' voices(language = "en")
#' speak("Your order shipped this morning.", "order.mp3", voice = "gb_jane_neutral")
#'
#' # read a summary of a document
#' doc <- ocr("report.pdf")
#' summary <- chat_complete(doc, "Summarise this report in three sentences.")
#' speak(chat_text(summary), "summary.mp3", voice = "gb_jane_neutral")
speak <- function(text,
                  path,
                  voice,
                  ...,
                  model = "voxtral-mini-tts-3",
                  language = NULL,
                  overwrite = FALSE,
                  options = list()) {
  check_dots_empty()
  check_string(text)
  check_string(path)
  check_string(voice)
  check_string(model)
  if (!is.null(language)) check_string(language)
  check_options(options, c("input", "model", "voice_id", "language", "response_format", "stream"))
  format <- audio_format(path)
  # before paying for it
  check_can_write(path, overwrite)
  if (!dir.exists(dirname(path))) {
    cli::cli_abort("There is no folder {.path {dirname(path)}}.")
  }

  fields <- compact(list(
    input = text, model = model, voice_id = voice, language = language, response_format = format
  ))
  audio <- resp_speak(perform(req_speak(c(fields, options))))
  writeBin(audio, path)
  invisible(path)
}

req_speak <- function(fields, error_call = caller_env()) {
  httr2::req_body_json(req_gagnant("v1", "audio", "speech", error_call = error_call), fields)
}

resp_speak <- function(resp) {
  jsonlite::base64_dec(httr2::resp_body_json(resp)$audio_data)
}

audio_format <- function(path, error_call = caller_env()) {
  formats <- c("mp3", "wav", "flac", "opus", "pcm")
  format <- tolower(sub("^.*[.]", "", basename(path)))
  if (!format %in% formats) {
    cli::cli_abort("The extension of {.arg path} must be one of {.or {.val {formats}}}.", call = error_call)
  }
  format
}

#' @rdname speak
#' @export
voices <- function(language = NULL, type = c("all", "preset", "custom"), max = Inf) {
  type <- arg_match(type)
  check_max(max)
  if (!is.null(language) && (!is.character(language) || anyNA(language))) {
    cli::cli_abort("{.arg language} must be a character vector, not {.obj_type_friendly {language}}.")
  }
  items <- list()
  token <- NULL
  repeat {
    req <- httr2::req_url_query(
      req_gagnant("v2", "audio", "voices"),
      page_size = min(100, ceiling(max)), page_token = token, type = type, language = language,
      .multi = "explode"
    )
    body <- httr2::resp_body_json(perform(req))
    items <- c(items, body$data)
    token <- body[["next_page_token"]]
    if (length(body$data) == 0 || is.null(token) || length(items) >= max) break
  }

  items <- utils::head(items, max)
  tibble(
    slug = field(items, "slug"),
    name = field(items, "name"),
    languages = lapply(items, function(x) as.character(unlist(x$languages))),
    gender = field(items, "gender"),
    type = field(items, "type"),
    id = field(items, "id"),
    voice = items
  )
}
