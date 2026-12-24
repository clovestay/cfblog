#!/usr/bin/env Rscript
# Quarto pre-render step: validate data/feed.yml, then write
#   feed-listing.yml      approved items, newest first (Feed page, home page)
#   news-listing.yml      approved news items, newest first (News page, home page)
#   featured-listing.yml  featured papers + news, most recently featured first
#                         (Featured page)
#   featured-feed-listing.yml  featured papers only (home page)
#   featured-news-listing.yml  featured news only (top of the News page)
# Set CFBLOG_FEED=path/to/other.yml to preview with a different feed file.

source("R/utils.R")
load_pipeline("R")

# Validate one feed file; stop the render on problems.
check_feed_file <- function(path, vocabulary) {
  problems <- validate_feed_file(path, vocabulary)
  if (nrow(problems) > 0) {
    purrr::walk2(problems$id, problems$problem, \(id, msg) cli::cli_bullets(c(x = "{id}: {msg}")))
    cli::cli_alert_danger("{path} is invalid; fix it before rendering.")
    quit(status = 1)
  }
  read_feed(path)
}

build_listing_main <- function() {
  feed_path <- Sys.getenv("CFBLOG_FEED", "data/feed.yml")
  news_path <- Sys.getenv("CFBLOG_NEWS", "data/news.yml")
  vocabulary <- read_yaml_utf8("config/ingest.yml")$tags$vocabulary

  feed <- check_feed_file(feed_path, vocabulary)
  news <- check_feed_file(news_path, vocabulary)
  items <- approved_items(feed)
  news_items <- approved_items(news)
  featured <- featured_items(dplyr::bind_rows(feed, news))
  write_feed_listing(items, "feed-listing.yml")
  write_feed_listing(news_items, "news-listing.yml")
  write_feed_listing(featured, "featured-listing.yml")
  write_feed_listing(featured_items(feed), "featured-feed-listing.yml")
  write_feed_listing(featured_items(news), "featured-news-listing.yml")
  cli::cli_alert_info("Feed listing: {nrow(items)} approved item{?s} from {feed_path}")
  cli::cli_alert_info("News listing: {nrow(news_items)} approved item{?s} from {news_path}")
  cli::cli_alert_info("Featured listing: {nrow(featured)} item{?s} ({sum(featured$source_type == 'news')} news)")

  # Subscribe forms post to Buttondown; warn while the username is a placeholder.
  username <- read_yaml_utf8("_quarto.yml")$newsletter$buttondown %||% ""
  if (username %in% c("", "USERNAME")) {
    cli::cli_alert_warning("Set `newsletter: buttondown:` in _quarto.yml: subscribe forms are not live yet.")
  }
}

if (sys.nframe() == 0L) build_listing_main()
