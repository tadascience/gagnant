# From a podcast to notes

A recording is hard to search. This article turns 34 minutes of a
podcast into a transcript with the name of who speaks, then into a list
of topics and a table of R packages. Then it checks them, and says what
went wrong.

The recording is [episode 232 of R Weekly
Highlights](https://serve.podhome.fm/episodepage/r-weekly-highlights/232),
of 26 June 2026, by Eric Nantz and Mike Thomas. Thank you to Eric Nantz
for the permission to use it. The podcast is © Eric Nantz: the quotes
below are not under the licence of gagnant.

The results are the ones of 27 December 2026: another run can give
others.

## Who said what

[`transcribe()`](https://tada.science/gagnant/reference/transcribe.md)
can tell the speakers apart. To have their names rather than
`speaker_1`, give a few seconds of each voice. Here, they are cut from
the episode with [ffmpeg](https://ffmpeg.org):

``` r

clip <- function(from, to, path) {
  system2("ffmpeg", c("-ss", from, "-to", to, "-i", "episode.mp3", path))
  path
}
voices <- c(
  "Eric Nantz" = clip(91.1, 102.8, "eric.mp3"),
  "Mike Thomas" = clip(432.7, 446.5, "mike.mp3")
)
```

`context_bias` is for the names that a model may not spell right. These
come from the notes of the episode, and from what its three stories are
about:

``` r

library(gagnant)

talk <- transcribe(
  "episode.mp3",
  model = "voxtral-mini-transcribe-3-1", # the default model does not take voices
  language = "en",
  speaker_references = voices,
  context_bias = c(
    "R Weekly", "Eric Nantz", "Mike Thomas", "Rousseeuw Prize", "R Core Team",
    "rOpenSci", "Sharon Machlis", "btw", "Claude Code"
  )
)
segments <- transcription_segments(talk)
```

This took 54 seconds, for about 13 cents. Save the result, for example
with [`saveRDS()`](https://rdrr.io/r/base/readRDS.html): it is what
costs the most. There are 337 segments, such as:

| Start | Speaker | Text |
|----|----|----|
| 28:03 | Mike Thomas | And I guess the last one that I will talk about here in her blog post is the use of the btw R package. |
| 28:12 | Mike Thomas | I don’t know if we say by the way or btw. |

Ask for the voices of people who agree to it: a recording of a voice is
personal data.

## Check the transcript

The podcast publishes a transcript, made with another tool. It is not
the truth either, but the places where the two differ are the ones to
listen to.

**The speakers** are the same for all but 13 of 1,880 seconds. These are
in three places, where one person starts to speak just after the other.

**The names** are where the two differ most:

| gagnant | Published transcript | In the hints? |
|----|----|----|
| Rousseeuw Prize | Russo Prize | yes |
| Claude Code | Clog Code, Claude Coat, ClaudeCode, Cloud Code | yes |
| Leuven | Lovun | no |
| Jeroen Ooms | Yaron Ooms | no |
| R OpenSci, our OpenSci | ropensci, R Open Sci, our open side | yes |
| Martin Mochskler | Martin Moxkler | no |
| BS live | BSLIB | no |

The last two names should be Martin Maechler and bslib. Hints are only
hints: rOpenSci was one of them. We did not run it without any, so we
cannot say which of these names they fixed. [A second
transcription](#give-the-names-that-were-wrong) says more.

## Ask for notes

Put the time and the speaker in front of each segment. The transcript is
then an earlier message, `user`, and the question is the prompt:

``` r

clock <- function(x) sprintf("%02d:%02d", as.integer(x) %/% 60L, as.integer(x) %% 60L)
transcript <- paste0(
  "[", clock(segments$start), "] ", segments$speaker, ": ", segments$text,
  collapse = "\n"
)
```

We first asked for everything at once: “List its main topics, in order,
and all the R packages that are mentioned. Leave out what is not an R
package.” The answer followed a
[schema](https://tada.science/gagnant/articles/extract.md) with two
arrays, `topics` and `packages`.

The topics are the three stories of the episode. The times are close to
the chapters of the podcast, but not the same:

| Topic | Start | Chapter |
|----|----|----|
| R Project awarded the 2026 Rousseeuw Prize for Statistics | 01:55 | 01:55 |
| R OpenSci celebrates maintainers and their contributions | 11:15 | 10:52 |
| Sharon Machlis’ 10 tips for better R code from AI coding agents | 18:06 | 17:55 |

The packages were a failure. In 11 of the 12 rows, the package was “R”,
with quotes such as:

> You want to let it plan things first. That is what often is called
> plan mode.

This quote is in the transcript, as are 10 of the 11 others. **An exact
quote shows that something was said, not that it supports the row.**

## Ask a better question

The second question is only about packages, and says what is not one.
The schema asks for the name twice: as it was `heard`, which can be
checked, and as it is on CRAN, which is a guess of the model.

``` r

schema <- r"({
  "type": "object",
  "properties": {
    "packages": {
      "type": "array",
      "items": {
        "type": "object",
        "properties": {
          "heard": {"type": "string", "description": "The name, exactly as it is in the transcript"},
          "package": {"type": ["string", "null"], "description": "The name of the package on CRAN, or null if you are not sure"},
          "quote": {"type": "string", "description": "The sentence with the name, copied exactly from the transcript"}
        },
        "required": ["heard", "package", "quote"],
        "additionalProperties": false
      }
    }
  },
  "required": ["packages"],
  "additionalProperties": false
})"

question <- paste(
  "This is the transcript of a podcast about R. Which add-on packages for R do the speakers name?",
  "Give one row for each package. R itself, Python packages, companies, projects and AI tools are not R packages.",
  "The transcript was made by a machine, so the name of a package can be spelled wrong, or as ordinary words."
)

reply <- chat_complete(question, user = transcript, schema = schema, temperature = 0)
packages <- chat_data(reply)$packages
```

We do not ask who said it, or when. R can find both, from the quote:

``` r

simplify <- function(x) gsub("[^[:alnum:]]", "", tolower(x))

# the segment where a quote starts: it can end in another one
find_segment <- function(quote) {
  text <- simplify(segments$text)
  at <- regexpr(simplify(quote), paste(text, collapse = ""), fixed = TRUE)
  if (at < 0) return(NA)
  findInterval(at, cumsum(c(1, nchar(text)))[seq_along(text)])
}
has_name <- function(name, quote) grepl(simplify(name), simplify(quote), fixed = TRUE)

row <- vapply(packages$quote, find_segment, 1L)
packages$start <- clock(segments$start[row])
packages$speaker <- segments$speaker[row]
packages$in_quote <- mapply(has_name, packages$heard, packages$quote)
```

This took 4 seconds. The quotes are all in the transcript, and have the
name in them:

| Heard       | Package    | Start | Speaker     |
|-------------|------------|-------|-------------|
| Targets     | targets    | 13:19 | Eric Nantz  |
| Shiny State | shinystate | 13:46 | Eric Nantz  |
| Magic       | magick     | 15:37 | Mike Thomas |
| PDF tools   | pdftools   | 15:37 | Mike Thomas |
| Qualtrics   | qualtRics  | 15:53 | Mike Thomas |
| btw         | btw        | 28:03 | Mike Thomas |

The six packages are right, even when the transcript is not: the model
knows that Jeroen Ooms works on magick, not on “Magic”.

## What is missing

Checks on the rows say nothing about the rows that are not there. For
that, we read the transcript:

| Start | In the transcript                 | Package   |
|-------|-----------------------------------|-----------|
| 21:56 | “if I’m building a shiny app”     | shiny     |
| 21:56 | “the golden framework”            | golem     |
| 22:10 | “BS live for the UI”              | bslib     |
| 24:22 | “I want to stay in the tidyverse” | tidyverse |

Two of these are errors of the transcript that the notes inherit: golem
and bslib.

## Give the names that were wrong

Now that we know which names are wrong, they can be hints too. We made a
second transcription, with the same hints and five more:

``` r

more <- c("Martin Maechler", "Peter Dalgaard", "Ross Ihaka", "bslib", "golem")
```

All five are now right:

| Start | First transcript     | Second transcript   |
|-------|----------------------|---------------------|
| 03:04 | Martin Mochskler     | Martin Maechler     |
| 03:04 | Peter Delgard        | Peter Dalgaard      |
| 04:04 | Ross Ahaka           | Ross Ihaka          |
| 21:56 | the golden framework | the golem framework |
| 22:10 | BS live              | bslib               |
| 03:04 | Kurt Hornik          | Kurt Hornick        |

The last row is the other way around: Kurt Hornik was right, was not in
the hints, and is now wrong. rOpenSci is still not right. Otherwise,
only a few words such as “you know” differ, out of 5,600, and the
speakers are the same.

This is one run, about names that we had already seen: it does not
measure how well hints work. But a second transcription costs as much as
the first, so give all the names that you know from the start, such as
the people and the packages of the show notes and of the pages they link
to.

## For your recordings

- **Keep the three steps apart:** the transcript, the notes, the checks.
  The transcript is the expensive one: save it.
- **Ask one thing at a time.** The question that asked for less gave
  more.
- **Let R do what R can do,** such as finding when something was said,
  and by whom.
- **Listen to what matters.** With the start of each row, that takes
  seconds rather than 34 minutes.
