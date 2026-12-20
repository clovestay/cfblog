#!/usr/bin/env Rscript
# Quarto pre-render step: validate data/feed.yml, then write
#   feed-listing.yml      approved items, newest first (Feed page, home page)
#   featured-listing.yml  the current featured item, or [] (home page)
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

  feed <- read_feed(feed_path)
  items <- approved_items(feed)
  featured <- featured_item(feed)
  write_feed_listing(items, "feed-listing.yml")
  write_feed_listing(featured, "featured-listing.yml")
  cli::cli_alert_info("Feed listing: {nrow(items)} approved item{?s} from {feed_path}")
  if (nrow(featured) == 0) {
    cli::cli_alert_info("No featured item (set `featured: YYYY-MM-DD` on an approved item).")
  } else {
    cli::cli_alert_info("Featured: {featured$title} ({featured$featured})")
  }
}

if (sys.nframe() == 0L) build_listing_main()
