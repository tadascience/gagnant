# The answers of vignettes/articles/podcast.Rmd. Run by hand: it costs money (about 13
# cents for each of the two transcriptions of 34 minutes), sends the recording to Mistral, and needs
# MISTRAL_API_KEY and ffmpeg.
#
# Usage: Rscript data-raw/article/podcast.R <folder with episode.mp3 and transcript.html> <results folder>
#
# The recording is episode 232 of R Weekly Highlights, used with the permission of Eric Nantz:
# https://serve.podhome.fm/episodepage/r-weekly-highlights/232
# transcript.html is the transcript published with it. Neither is in this repository.
#
# Each step is saved, and is not run again. With `dry` as a third argument, nothing is
# sent: the published transcript replaces the one of Mistral, and a made-up reply the notes.
args <- commandArgs(TRUE)
dir <- normalizePath(args[1])
out <- args[2]
dry <- identical(args[3], "dry")
dir.create(out, showWarnings = FALSE, recursive = TRUE)
devtools::load_all(quiet = TRUE)

step <- function(name, code) {
  path <- file.path(out, paste0(name, ".rds"))
  if (file.exists(path)) return(readRDS(path))
  start <- Sys.time()
  value <- force(code)
  value <- list(value = value, seconds = as.numeric(Sys.time() - start, units = "secs"))
  saveRDS(value, path)
  cat(sprintf("%-12s %5.1f s\n", name, value$seconds))
  value
}

# The published transcript --------------------------------------------------

read_published <- function(path) {
  html <- paste(readLines(path, warn = FALSE), collapse = "")
  parts <- regmatches(html, gregexpr("<(cite|time|p)>.*?</\\1>", html, perl = TRUE))[[1]]
  tag <- sub("^<([a-z]+)>.*", "\\1", parts)
  value <- trimws(gsub("<[^>]+>", "", parts))
  speakers <- sub(":$", "", value[tag == "cite"])
  clock <- function(x) vapply(strsplit(x, ":"), function(t) sum(as.numeric(t) * c(3600, 60, 1)), 1)
  text <- which(tag == "p")
  stopifnot(tag[text - 1] == "time")
  tibble(
    start = clock(value[text - 1]),
    speaker = speakers[cumsum(tag == "cite")[text]],
    text = value[text]
  )
}
published <- read_published(file.path(dir, "transcript.html"))

# The transcript -----------------------------------------------------------

# One voice in each, between two pauses.
clip <- function(name, from, to) {
  path <- file.path(out, paste0(name, ".mp3"))
  status <- system2("ffmpeg", c(
    "-v", "error", "-y", "-ss", from, "-to", to,
    "-i", shQuote(file.path(dir, "episode.mp3")), shQuote(path)
  ))
  stopifnot(status == 0)
  path
}
voices <- c(
  "Eric Nantz" = clip("eric", 91.1, 102.8),
  "Mike Thomas" = clip("mike", 432.7, 446.5)
)

# From the show notes and the three highlights, so known before listening.
terms <- c(
  "R Weekly", "Eric Nantz", "Mike Thomas", "Rousseeuw Prize", "R Core Team",
  "rOpenSci", "Sharon Machlis", "btw", "Claude Code"
)

get_transcript <- function(terms) if (dry) {
  new_transcription(list(
    text = paste(published$text, collapse = " "),
    segments = Map(
      function(start, end, speaker_id, text) list(start = start, end = end, speaker_id = speaker_id, text = text),
      published$start, c(published$start[-1], 2017), published$speaker, published$text, USE.NAMES = FALSE
    )
  ))
} else {
  transcribe(
    file.path(dir, "episode.mp3"),
    model = "voxtral-mini-transcribe-3-1", language = "en",
    speaker_references = voices, context_bias = terms
  )
}
talk <- step("transcript", get_transcript(terms))
segments <- transcription_segments(talk$value)

# The notes ----------------------------------------------------------------

clock <- function(x) sprintf("%02d:%02d", as.integer(x) %/% 60L, as.integer(x) %% 60L)
lines <- paste0("[", clock(segments$start), "] ", segments$speaker, ": ", segments$text)

schema <- r"({
  "type": "object",
  "properties": {
    "topics": {
      "type": "array",
      "items": {
        "type": "object",
        "properties": {
          "start": {"type": "string", "description": "When the topic starts, as mm:ss"},
          "title": {"type": "string"},
          "summary": {"type": "string", "description": "One sentence"}
        },
        "required": ["start", "title", "summary"],
        "additionalProperties": false
      }
    },
    "packages": {
      "type": "array",
      "items": {
        "type": "object",
        "properties": {
          "package": {"type": "string", "description": "Name of the R package"},
          "speaker": {"type": "string", "description": "Who mentions it first"},
          "start": {"type": "string", "description": "When, as mm:ss"},
          "quote": {"type": "string", "description": "The exact words that mention it, copied from the transcript"}
        },
        "required": ["package", "speaker", "start", "quote"],
        "additionalProperties": false
      }
    }
  },
  "required": ["topics", "packages"],
  "additionalProperties": false
})"
question <- "This is the transcript of a podcast. List its main topics, in order, and all the R packages that are mentioned. Leave out what is not an R package."

notes <- step("notes", if (dry) {
  list(data = list(
    topics = tibble(start = "01:55", title = "made up", summary = "made up"),
    packages = tibble(
      package = c("btw", "dplyr"), speaker = c("Mike Thomas", "Eric Nantz"), start = c("28:11", "10:00"),
      quote = c("this BTW package really lets your coding agent access", "not in the episode")
    )
  ))
} else {
  reply <- chat_complete(question, user = paste(lines, collapse = "\n"), schema = schema, temperature = 0)
  saveRDS(reply, file.path(out, "raw-notes.rds"))
  list(data = chat_data(reply), usage = chat_usage(reply))
})

# The first answer had 12 rows, 11 of them about R itself. So ask again, for packages only,
# and say what to do with names that the transcript spells wrong.
package_schema <- r"({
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
package_question <- paste(
  "This is the transcript of a podcast about R. Which add-on packages for R do the speakers name?",
  "Give one row for each package. R itself, Python packages, companies, projects and AI tools are not R packages.",
  "The transcript was made by a machine, so the name of a package can be spelled wrong, or as ordinary words."
)
again <- step("packages", if (dry) {
  list(data = tibble(heard = "BTW", package = "btw", quote = "this BTW package really lets your coding agent access"))
} else {
  reply <- chat_complete(package_question, user = paste(lines, collapse = "\n"), schema = package_schema, temperature = 0)
  saveRDS(reply, file.path(out, "raw-packages.rds"))
  list(data = chat_data(reply)$packages, usage = chat_usage(reply))
})

# The checks ---------------------------------------------------------------

simplify <- function(x) gsub("[^[:alnum:]]", "", tolower(x))

# A quote can start in one segment and end in another: look in the whole text, then
# find the segment where it starts.
find_quote <- function(quote, segments) {
  text <- simplify(segments$text)
  at <- regexpr(simplify(quote), paste(text, collapse = ""), fixed = TRUE)
  if (at < 0 || !nzchar(simplify(quote))) return(NA_integer_)
  findInterval(at, cumsum(c(1, nchar(text)))[seq_along(text)])
}

packages <- notes$value$data$packages
row <- vapply(packages$quote, find_quote, 1L, segments = segments, USE.NAMES = FALSE)
packages$found_at <- ifelse(is.na(row), NA, clock(segments$start[row]))
packages$found_speaker <- segments$speaker[row]

again <- again$value$data
row <- vapply(again$quote, find_quote, 1L, segments = segments, USE.NAMES = FALSE)
again$start <- ifelse(is.na(row), NA, clock(segments$start[row]))
again$speaker <- segments$speaker[row]
# the name must be in its quote
again$in_quote <- mapply(function(name, quote) grepl(simplify(name), simplify(quote), fixed = TRUE), again$heard, again$quote)

# Who speaks, each second, in the two transcripts. The published one has no end times,
# so only the seconds that a segment of ours covers are compared.
seconds <- unlist(Map(
  function(from, to) seq(ceiling(from), length.out = max(0, ceiling(to) - ceiling(from))),
  segments$start, segments$end
))
ours <- segments$speaker[findInterval(seconds, segments$start)]
theirs <- published$speaker[pmax(1, findInterval(seconds, published$start))]

options(width = 160)
cat("\nSpeakers, in seconds (ours in rows, published in columns)\n")
print(table(ours, theirs, useNA = "ifany"))
cat("\nTopics\n"); print(as.data.frame(notes$value$data$topics), right = FALSE)
cat("\nPackages\n"); print(as.data.frame(packages), right = FALSE)
cat("\nPackages, second question\n"); print(as.data.frame(again), right = FALSE)
cat("\nSeconds where the speakers differ:", clock(seconds[ours != theirs]), "\n")
cat("\nNames: number of times in ours and in the published transcript\n")
count <- function(term, text) lengths(regmatches(text, gregexpr(term, text, fixed = TRUE)))
print(data.frame(
  term = terms,
  ours = vapply(terms, count, 1L, text = paste(segments$text, collapse = " ")),
  published = vapply(terms, count, 1L, text = paste(published$text, collapse = " ")),
  row.names = NULL
))

utils::write.csv(segments, file.path(out, "podcast-segments.csv"), row.names = FALSE)
utils::write.csv(packages, file.path(out, "podcast-packages-first.csv"), row.names = FALSE)
utils::write.csv(again, file.path(out, "podcast-packages.csv"), row.names = FALSE)

# The second transcription --------------------------------------------------

# The same, with the names that the first one got wrong. They were chosen after reading it.
more_terms <- c("Martin Maechler", "Peter Dalgaard", "Ross Ihaka", "bslib", "golem")
talk_2 <- step("transcript-2", get_transcript(c(terms, more_terms)))
segments_2 <- transcription_segments(talk_2$value)
utils::write.csv(segments_2, file.path(out, "podcast-segments-2.csv"), row.names = FALSE)

cat("\nNames: number of times in the first and in the second transcript\n")
print(data.frame(
  term = c(terms, more_terms),
  first = vapply(c(terms, more_terms), count, 1L, text = paste(segments$text, collapse = " ")),
  second = vapply(c(terms, more_terms), count, 1L, text = paste(segments_2$text, collapse = " ")),
  row.names = NULL
))
