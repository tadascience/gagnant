# Transcribe audio

`transcribe()` turns a recording into text. Get what it says with:

- `transcription_text()`: the text, as a string.

- `transcription_segments()`: when each part was said, and by whom.

## Usage

``` r
transcribe(
  audio,
  ...,
  model = "voxtral-mini-transcribe-3",
  language = NULL,
  timestamps = FALSE,
  diarize = FALSE,
  speaker_references = NULL,
  context_bias = NULL,
  stream = FALSE,
  options = list()
)

transcription_text(x)

transcription_segments(x)
```

## Arguments

- audio:

  The recording: the path of a file, a URL, or a file from
  [`file_upload()`](https://tada.science/gagnant/reference/files.md)
  with `purpose = "audio"`.

- ...:

  These dots are for future extensions and must be empty.

- model:

  The model.

- language:

  The language of the recording, such as `"fr"`. By default, the model
  detects it.

- timestamps:

  Get the time of each segment?

- diarize:

  Tell the speakers apart? This also gets the time of each segment.

- speaker_references:

  Short recordings of people who speak, to have their names rather than
  `speaker_1`: a named vector of paths, such as `c(Ada = "ada.wav")`.
  Each should last 3 to 15 seconds. It turns on `diarize`. Not all
  models can do this: `"voxtral-mini-transcribe-3-1"` and
  `"voxtral-small-transcribe-3"` can, but not the default one.

- context_bias:

  Names and terms to spell right, as a character vector.

- stream:

  Show the text as it arrives? Can also be a function, called with each
  new piece of text.

- options:

  Other fields of the request, as a named list.

- x:

  A result of `transcribe()`.

## Value

- `transcribe()`: a `gagnant_transcription` object, a list with the
  fields that the API returned. It is invisible when `stream = TRUE`.

- `transcription_text()`: a string.

- `transcription_segments()`: a tibble with one row per segment, and the
  columns `start` and `end`, in seconds, `speaker` and `text`. It has no
  rows without `timestamps` or `diarize`.

## Examples

``` r
if (FALSE) { # \dontrun{
talk <- transcribe("talk.mp3", language = "en", context_bias = c("tidyverse", "httr2"))
transcription_text(talk)

# who said what, and when
interview <- transcribe("interview.wav", diarize = TRUE)
transcription_segments(interview)

# the text can be used in a chat
chat_complete("Summarise this talk in three points.", user = transcription_text(talk))
} # }
```
