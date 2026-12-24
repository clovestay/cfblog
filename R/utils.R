# Shared constants and small helpers for the feed pipeline.

`%||%` <- rlang::`%||%`

# NA-coalescing for scalars: x unless it is missing/NA, else y.
`%|%` <- function(x, y) if (length(x) == 0 || is.na(x)) y else x

USER_AGENT <- "cfblog-feed-ingest (R httr2)"

# Canonical field order for items in data/feed.yml.
FEED_FIELDS <- c(
  "id", "doi", "pmid", "title", "authors", "source", "source_type", "via",
  "url", "published_date", "ingested_date", "abstract", "tags", "status", "note",
  "featured",  # owner: YYYY-MM-DD date to feature an approved item
  "takeaway"   # owner: one-line takeaway shown under featured items on the home page
)
SCALAR_FIELDS <- setdiff(FEED_FIELDS, "tags")

STATUSES <- c("pending", "approved", "rejected")
SOURCE_TYPES <- c("preprint", "journal", "news")

# Today's date in UTC (CI runs in UTC; keep local runs consistent).
today_utc <- function() {
  as.Date(format(Sys.time(), tz = "UTC", "%Y-%m-%d"))
}

# Fields a fetcher must return; finalize_items() derives the rest.
FETCH_FIELDS <- setdiff(FEED_FIELDS, c("id", "ingested_date", "tags", "status", "note", "featured", "takeaway"))

# Fetchers may add transient columns (e.g. PubMed `pub_types`) used by
# filters; finalize_items() keeps only FEED_FIELDS.
empty_fetched <- function() {
  tibble::as_tibble(purrr::map(rlang::set_names(c(FETCH_FIELDS, "pub_types")), \(f) character()))
}

# Zero-row items tibble with the full schema.
empty_items <- function() {
  cols <- purrr::map(rlang::set_names(SCALAR_FIELDS), \(f) character())
  tibble::as_tibble(c(cols, list(tags = list())))[FEED_FIELDS]
}

# Read/write text files as UTF-8 regardless of the session locale.
read_utf8 <- function(path) readLines(path, warn = FALSE, encoding = "UTF-8")

# yaml::read_yaml() re-encodes to the session locale, which mangles UTF-8
# under a C locale; parse the raw UTF-8 text instead.
read_yaml_utf8 <- function(path) {
  yaml::yaml.load(paste(read_utf8(path), collapse = "\n"))
}

write_utf8 <- function(lines, path) {
  force(lines)  # evaluate before truncating, in case `lines` reads `path`
  con <- file(path, open = "wb")
  on.exit(close(con))
  writeLines(enc2utf8(lines), con, useBytes = TRUE)
  invisible(path)
}

# Source every function file in R/ (used by scripts/ and tests).
load_pipeline <- function(dir = "R") {
  files <- list.files(dir, pattern = "[.]R$", full.names = TRUE)
  purrr::walk(files, source)
  invisible(files)
}
