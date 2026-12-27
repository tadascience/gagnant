#' Transcribe audio
#'
#' @description
#' `transcribe()` turns a recording into text. Get what it says with:
#'
#' * `transcription_text()`: the text, as a string.
#' * `transcription_segments()`: when each part was said, and by whom.
#'
#' @param audio The recording: the path of a file, a URL, or a file from
#'   [file_upload()] with `purpose = "audio"`.
#' @param ... These dots are for future extensions and must be empty.
#' @param model The model.
#' @param language The language of the recording, such as `"fr"`. By default, the
#'   model detects it.
#' @param timestamps Get the time of each segment?
#' @param diarize Tell the speakers apart? This also gets the time of each segment.
#' @param speaker_references Short recordings of people who speak, to have their
#'   names rather than `speaker_1`: a named vector of paths, such as
#'   `c(Ada = "ada.wav")`. Each should last 3 to 15 seconds. It turns on `diarize`.
#'   Not all models can do this: `"voxtral-mini-transcribe-3-1"` and
#'   `"voxtral-small-transcribe-3"` can, but not the default one.
#' @param context_bias Names and terms to spell right, as a character vector.
#' @param stream Show the text as it arrives? Can also be a function, called with
#'   each new piece of text.
#' @param options Other fields of the request, as a named list.
#' @param x A result of `transcribe()`.
#'
#' @return
#' * `transcribe()`: a `gagnant_transcription` object, a list with the fields that
#'   the API returned. It is invisible when `stream = TRUE`.
#' * `transcription_text()`: a string.
#' * `transcription_segments()`: a tibble with one row per segment, and the columns
#'   `start` and `end`, in seconds, `speaker` and `text`. It has no rows without
#'   `timestamps` or `diarize`.
#'
#' @export
#' @examples
#' \dontrun{
#' talk <- transcribe("talk.mp3", language = "en", context_bias = c("tidyverse", "httr2"))
#' transcription_text(talk)
#'
#' # who said what, and when
#' interview <- transcribe("interview.wav", diarize = TRUE)
#' transcription_segments(interview)
#'
#' # the text can be used in a chat
#' chat_complete("Summarise this talk in three points.", user = transcription_text(talk))
#' }
transcribe <- function(audio,
                       ...,
                       model = "voxtral-mini-transcribe-3",
                       language = NULL,
                       timestamps = FALSE,
                       diarize = FALSE,
                       speaker_references = NULL,
                       context_bias = NULL,
                       stream = FALSE,
                       options = list()) {
  check_dots_empty()
  check_string(model)
  if (!is.null(language)) check_string(language)
  check_bool(timestamps)
  check_bool(diarize)
  if (!is.null(context_bias) && (!is.character(context_bias) || anyNA(context_bias))) {
    cli::cli_abort("{.arg context_bias} must be a character vector, not {.obj_type_friendly {context_bias}}.")
  }
  check_options(options, c(
    "file", "file_url", "file_id", "model", "language", "timestamp_granularities",
    "diarize", "speaker_references", "context_bias", "stream"
  ))
  streaming <- check_stream(stream)
  references <- speaker_fields(speaker_references)
  diarize <- diarize || length(references) > 0

  fields <- c(
    audio_field(audio),
    compact(list(
      model = model,
      language = language,
      timestamp_granularities = if (timestamps || diarize) "segment",
      diarize = if (diarize) TRUE,
      stream = if (streaming) TRUE
    )),
    set_names(as.list(context_bias), rep("context_bias", length(context_bias))),
    references,
    form_options(options)
  )
  req <- req_transcribe(fields)
  if (!streaming) {
    return(resp_transcribe(perform(req)))
  }
  call <- current_env()
  with_stream(stream, function(on_text) stream_transcription(req, on_text, error_call = call))
}

req_transcribe <- function(fields, error_call = caller_env()) {
  req <- req_gagnant("v1", "audio", "transcriptions", error_call = error_call)
  # everything in a form is text
  fields <- lapply(fields, function(x) if (is.logical(x)) tolower(x) else if (is.numeric(x)) format(x, digits = 15) else x)
  httr2::req_body_multipart(req, !!!fields)
}

resp_transcribe <- function(resp) {
  new_transcription(httr2::resp_body_json(resp))
}

new_transcription <- function(x) {
  structure(x, class = "gagnant_transcription")
}

audio_field <- function(audio, error_call = caller_env()) {
  if (inherits(audio, "gagnant_file")) {
    return(list(file_id = audio$id))
  }
  check_string(audio, arg = "audio", error_call = error_call)
  if (is_url(audio)) {
    return(list(file_url = audio))
  }
  check_file_exists(audio, arg = "audio", error_call = error_call)
  list(file = curl::form_file(audio))
}

speaker_fields <- function(paths, error_call = caller_env()) {
  if (is.null(paths)) {
    return(list())
  }
  if (!is.character(paths) || !is_named(paths)) {
    cli::cli_abort("{.arg speaker_references} must be a named vector of paths.", call = error_call)
  }
  for (path in paths) check_file_exists(path, arg = "speaker_references", error_call = error_call)
  set_names(lapply(paths, base64_file), paste0("speaker_references[", names(paths), "]"))
}

# A field with several values is repeated.
form_options <- function(options) {
  fields <- lapply(names(options), function(name) {
    values <- as.list(options[[name]])
    set_names(values, rep(name, length(values)))
  })
  unlist(fields, recursive = FALSE) %||% list()
}

# The last event has the same fields as a response without streaming. The text comes
# as segments when they are asked for, and as pieces of text otherwise.
stream_transcription <- function(req, on_text, error_call = caller_env()) {
  result <- NULL
  text <- character()
  text_event <- NULL
  perform_stream(req, error_call = error_call, function(event) {
    if (event$type %in% c("transcription.text.delta", "transcription.segment")) {
      # if both came, the text would be there twice
      text_event <<- text_event %||% event$type
      if (identical(event$type, text_event)) {
        text <<- c(text, event$text)
        on_text(event$text)
      }
    } else if (identical(event$type, "transcription.done")) {
      result <<- event
    }
  })
  if (is.null(result)) {
    warn_incomplete()
    result <- list(text = paste(text, collapse = ""))
  }
  result$type <- NULL
  new_transcription(result)
}

#' @rdname transcribe
#' @export
transcription_text <- function(x) {
  check_transcription(x)
  x[["text"]]
}

#' @rdname transcribe
#' @export
transcription_segments <- function(x) {
  check_transcription(x)
  segments <- x[["segments"]]
  tibble(
    start = field(segments, "start", double()),
    end = field(segments, "end", double()),
    speaker = field(segments, "speaker_id"),
    text = trimws(field(segments, "text"))
  )
}

check_transcription <- function(x, error_call = caller_env()) {
  if (!inherits(x, "gagnant_transcription")) {
    cli::cli_abort("{.arg x} must be a result of {.fn transcribe}, not {.obj_type_friendly {x}}.", call = error_call)
  }
}

#' @export
print.gagnant_transcription <- function(x, ...) {
  seconds <- x[["usage"]][["prompt_audio_seconds"]]
  details <- c(
    if (is.numeric(seconds)) plural(seconds, "second"),
    if (length(x[["segments"]])) plural(length(x[["segments"]]), "segment"),
    x[["language"]]
  )
  cat("<gagnant_transcription>", if (length(details)) paste(details, collapse = ", "), "\n")
  cat(strwrap(x[["text"]]), sep = "\n")
  invisible(x)
}
