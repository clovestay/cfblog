#!/usr/bin/env Rscript
# Quarto pre-render step: validate data/feed.yml and write feed-listing.yml
# (approved items only, newest first) for the Feed page listing.
# Set CFBLOG_FEED=path/to/other.yml to preview with a different feed file.

source("R/utils.R")
load_pipeline("R")

build_listing_main <- function() {
  feed_path <- Sys.getenv("CFBLOG_FEED", "data/feed.yml")
  vocabulary <- yaml::read_yaml("config/ingest.yml")$tags$vocabulary

  problems <- validate_feed_file(feed_path, vocabulary)
  if (nrow(problems) > 0) {
    purrr::walk2(problems$id, problems$problem, \(id, msg) cli::cli_bullets(c(x = "{id}: {msg}")))
    cli::cli_alert_danger("{feed_path} is invalid; fix it before rendering.")
    quit(status = 1)
  }

  items <- approved_items(read_feed(feed_path))
  write_feed_listing(items, "feed-listing.yml")
  cli::cli_alert_info("Feed listing: {nrow(items)} approved item{?s} from {feed_path}")
}

if (sys.nframe() == 0L) build_listing_main()
