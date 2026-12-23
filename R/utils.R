compact <- function(x) {
  x[!vapply(x, is.null, NA)]
}

# One value per element of a list of API objects, NA when a field is missing
# or null.
field <- function(x, name, type = character()) {
  vapply(x, function(item) {
    value <- item[[name]]
    if (is.null(value)) type[NA_integer_] else as.vector(value, typeof(type))
  }, type[NA_integer_], USE.NAMES = FALSE)
}

as_time <- function(x) {
  as.POSIXct(x, origin = "1970-01-01", tz = "UTC")
}

check_string <- function(x, arg = caller_arg(x), error_call = caller_env()) {
  if (!is_string(x) || is.na(x) || !nzchar(x)) {
    cli::cli_abort(
      "{.arg {arg}} must be a single string, not {.obj_type_friendly {x}}.",
      call = error_call
    )
  }
}

check_file_exists <- function(path, arg = caller_arg(path), error_call = caller_env()) {
  check_string(path, arg = arg, error_call = error_call)
  if (dir.exists(path)) {
    cli::cli_abort(
      "{.arg {arg}} must be a file, not a directory: {.path {path}}.",
      call = error_call
    )
  }
  if (!file.exists(path)) {
    cli::cli_abort(
      "File not found: {.path {path}}.",
      class = c("gagnant_error_file_not_found", "gagnant_error"),
      call = error_call
    )
  }
}

check_can_write <- function(path, overwrite, error_call = caller_env()) {
  existing <- path[file.exists(path)]
  if (!overwrite && length(existing)) {
    cli::cli_abort(
      c(
        "{cli::qty(existing)}File{?s} already exist{?s/}: {.path {existing}}.",
        i = "Use {.code overwrite = TRUE} to replace {cli::qty(existing)}{?it/them}."
      ),
      call = error_call
    )
  }
}

plural <- function(n, singular) {
  paste0(format(n, big.mark = ","), " ", singular, if (n != 1) "s")
}

check_max <- function(max, error_call = caller_env()) {
  if (!is_scalar_double(max) && !is_scalar_integer(max) || is.na(max) || max < 1) {
    cli::cli_abort("{.arg max} must be a number, at least 1.", call = error_call)
  }
}

# Dates such as 2025-05-27T11:34:40.142767Z, in UTC.
as_iso_time <- function(x) {
  as.POSIXct(x, format = "%Y-%m-%dT%H:%M:%OS", tz = "UTC")
}

base64_file <- function(path) {
  gsub("\n", "", jsonlite::base64_enc(readBin(path, "raw", file.size(path))), fixed = TRUE)
}
