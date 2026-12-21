#!/usr/bin/env Rscript
# Build this week's newsletter and save it to Buttondown as a DRAFT.
# Run from the project root:
#   Rscript scripts/newsletter.R --dry-run       # writes _newsletter_preview.md only
#   BUTTONDOWN_API_KEY=... Rscript scripts/newsletter.R [--days=N]

source("R/utils.R")
load_pipeline("R")

USAGE <- "Usage: Rscript scripts/newsletter.R [--dry-run] [--days=N] [--date=YYYY-MM-DD]"

parse_newsletter_args <- function(args) {
  opts <- list(dry_run = FALSE, days = NULL, date = NULL, help = FALSE)
  for (arg in args) {
    key <- sub("^--([^=]+).*$", "\\1", arg)
    value <- if (grepl("=", arg)) sub("^[^=]+=", "", arg) else NA
    switch(key,
      "dry-run" = opts$dry_run <- TRUE,
      "help" = opts$help <- TRUE,
      "days" = opts$days <- as.integer(value),
      "date" = opts$date <- as.Date(value),
      cli::cli_abort(c("Unknown argument {.arg {arg}}.", i = USAGE))
    )
  }
  opts
}

newsletter_main <- function(args = commandArgs(trailingOnly = TRUE)) {
  opts <- parse_newsletter_args(args)
  if (opts$help) return(cat(USAGE, "\n"))

  config <- read_yaml_utf8("config/newsletter.yml")
  site_url <- read_yaml_utf8("_quarto.yml")$website$`site-url`
  today <- opts$date %||% today_utc()
  from <- today - (opts$days %||% config$days %||% 7)

  items <- read_feed("data/feed.yml")
  news <- read_feed("data/news.yml")
  # Featured can be papers or news; featured items aren't repeated below.
  featured <- week_featured(dplyr::bind_rows(items, news), from, today)
  content <- list(
    featured = featured,
    posts = week_posts("posts", from, site_url, today),
    new_items = week_new_items(items, from, today, exclude_ids = featured$id),
    news = week_new_items(news, from, today, exclude_ids = featured$id)
  )
  cli::cli_alert_info(
    "Window {from + 1} to {today}: {nrow(content$featured)} featured, {nrow(content$posts)} post{?s}, {nrow(content$new_items)} other new item{?s}, {nrow(content$news)} news item{?s}"
  )

  subject <- sub("{date}", pretty_date(today), config$subject, fixed = TRUE)
  body <- newsletter_markdown(content, config, site_url)
  write_utf8(c(paste("Subject:", subject), "", body), "_newsletter_preview.md")
  set_gh_output("has_content", tolower(has_content(content)))

  if (!has_content(content)) {
    return(cli::cli_alert_warning("Nothing new this week; no draft created."))
  }
  if (opts$dry_run) {
    return(cli::cli_alert_info("Dry run: preview in _newsletter_preview.md (nothing sent to Buttondown)."))
  }

  api_key <- Sys.getenv("BUTTONDOWN_API_KEY")
  if (!nzchar(api_key)) cli::cli_abort("Set BUTTONDOWN_API_KEY (or use --dry-run).")
  resp <- buttondown_draft_request(subject, paste(body, collapse = "\n"), api_key, config) |>
    httr2::req_perform()
  draft <- httr2::resp_body_json(resp)
  cli::cli_alert_success("Draft created in Buttondown: {subject} (id {draft$id %||% '?'})")
}

if (sys.nframe() == 0L) newsletter_main()
