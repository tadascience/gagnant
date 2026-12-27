# Turn text into speech

- `speak()` reads a text aloud, and saves it in an audio file.

- `voices()` lists the voices.

## Usage

``` r
speak(
  text,
  path,
  voice,
  ...,
  model = "voxtral-mini-tts-3",
  language = NULL,
  overwrite = FALSE,
  options = list()
)

voices(language = NULL, type = c("all", "preset", "custom"), max = Inf)
```

## Arguments

- text:

  The text to read, as a string.

- path:

  The audio file to create. Its extension is the format: `.mp3`, `.wav`,
  `.flac`, `.opus`, or `.pcm`.

- voice:

  The voice: a `slug` or an `id` from `voices()`.

- ...:

  These dots are for future extensions and must be empty.

- model:

  The model.

- language:

  The language to speak, such as `"fr"`. By default, the model finds it
  from the text. For `voices()`, only list the voices for these
  languages.

- overwrite:

  Replace `path` if it exists?

- options:

  Other fields of the request, as a named list, such as
  `expressiveness`.

- type:

  Which voices to list: all of them, the ones that Mistral provides
  (`"preset"`), or yours (`"custom"`).

- max:

  Maximum number of voices to list.

## Value

- `speak()`: `path`, invisibly.

- `voices()`: a tibble with one row per voice. The `voice` column holds
  all the fields that the API returned.

## Say that it is synthetic

Tell the people who listen that the voice is generated. With
`options = list(watermarking = TRUE)`, Mistral also marks the audio, in
a way that cannot be heard.

## Examples

``` r
if (FALSE) { # \dontrun{
voices(language = "en")
speak("Your order shipped this morning.", "order.mp3", voice = "gb_jane_neutral")

# read a summary of a document
doc <- ocr("report.pdf")
summary <- chat_complete(doc, "Summarise this report in three sentences.")
speak(chat_text(summary), "summary.mp3", voice = "gb_jane_neutral")
} # }
```
