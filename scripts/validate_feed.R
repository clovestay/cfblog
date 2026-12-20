#!/usr/bin/env Rscript
# Validate data/feed.yml (structure, field names, statuses, tags, dates).
#   Rscript scripts/validate_feed.R [path/to/feed.yml]
# Exits non-zero if any problem is found.

source("R/utils.R")
load_pipeline("R")

validate_main <- function(args = commandArgs(trailingOnly = TRUE)) {
  path <- if (length(args) > 0) args[[1]] else "data/feed.yml"
  vocabulary <- yaml::read_yaml("config/ingest.yml")$tags$vocabulary
  problems <- validate_feed_file(path, vocabulary)

  if (nrow(problems) == 0) {
    cli::cli_alert_success("{path}: OK ({nrow(read_feed(path))} items)")
    return(invisible(TRUE))
  }
  cli::cli_alert_danger("{path}: {nrow(problems)} problem{?s}")
  purrr::walk2(problems$id, problems$problem, \(id, msg) cli::cli_bullets(c(x = "{id}: {msg}")))
  quit(status = 1)
}

if (sys.nframe() == 0L) validate_main()
