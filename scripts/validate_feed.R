#!/usr/bin/env Rscript
# Validate data/feed.yml and data/news.yml (structure, field names, statuses,
# tags, dates). Rscript scripts/validate_feed.R [path ...]
# Exits non-zero if any problem is found.

source("R/utils.R")
load_pipeline("R")

# TRUE if the file is valid; prints problems otherwise.
validate_one <- function(path, vocabulary) {
  problems <- validate_feed_file(path, vocabulary)
  if (nrow(problems) == 0) {
    cli::cli_alert_success("{path}: OK ({nrow(read_feed(path))} items)")
    return(TRUE)
  }
  cli::cli_alert_danger("{path}: {nrow(problems)} problem{?s}")
  purrr::walk2(problems$id, problems$problem, \(id, msg) cli::cli_bullets(c(x = "{id}: {msg}")))
  FALSE
}

validate_main <- function(args = commandArgs(trailingOnly = TRUE)) {
  paths <- if (length(args) > 0) args else c("data/feed.yml", "data/news.yml")
  vocabulary <- read_yaml_utf8("config/ingest.yml")$tags$vocabulary
  ok <- purrr::map_lgl(paths, \(p) validate_one(p, vocabulary))
  if (!all(ok)) quit(status = 1)
  invisible(TRUE)
}

if (sys.nframe() == 0L) validate_main()
