#!/usr/bin/env Rscript
# Ingest news items from Google News searches and open RSS feeds into
# data/news.yml (pending review, like papers). Run from the project root:
#   Rscript scripts/ingest_news.R --dry-run
#   Rscript scripts/ingest_news.R [--days=N] [--data-dir=data]

source("R/utils.R")
load_pipeline("R")

USAGE <- "Usage: Rscript scripts/ingest_news.R [--dry-run] [--days=N] [--data-dir=DIR] [--config=FILE]"

parse_news_args <- function(args) {
  opts <- list(dry_run = FALSE, days = NULL, data_dir = "data", config = "config/news.yml", help = FALSE)
  for (arg in args) {
    key <- sub("^--([^=]+).*$", "\\1", arg)
    value <- if (grepl("=", arg)) sub("^[^=]+=", "", arg) else NA
    switch(key,
      "dry-run" = opts$dry_run <- TRUE,
      "help" = opts$help <- TRUE,
      "days" = opts$days <- as.integer(value),
      "data-dir" = opts$data_dir <- value,
      "config" = opts$config <- value,
      cli::cli_abort(c("Unknown argument {.arg {arg}}.", i = USAGE))
    )
  }
  opts
}

news_main <- function(args = commandArgs(trailingOnly = TRUE)) {
  opts <- parse_news_args(args)
  if (opts$help) return(cat(USAGE, "\n"))

  news_config <- read_yaml_utf8(opts$config)
  config <- read_yaml_utf8("config/ingest.yml")   # keywords, tags, triage
  news_path <- file.path(opts$data_dir, "news.yml")
  ledger_path <- file.path(opts$data_dir, "news_seen.csv")
  days <- opts$days %||% news_config$lookback_days %||% 7
  window <- list(to = today_utc(), days = days, from = today_utc() - days)

  fetched <- run_channels(build_news_channels(news_config, days))

  existing <- read_feed(news_path)
  known <- dplyr::bind_rows(
    read_ledger(ledger_path),
    tibble::tibble(id = existing$id, doi = existing$doi, title_key = title_key(existing$title))
  )

  items <- fetched$items |>
    filter_news(window$from, news_config, config$keywords) |>
    finalize_items(window$to) |>
    dedupe_batch() |>
    drop_seen(known) |>
    triage_items(config)

  problems <- validate_items(items, config$tags$vocabulary)
  if (nrow(problems) > 0) {
    print(problems, n = Inf)
    cli::cli_abort("New news items failed validation (pipeline bug).")
  }

  channels <- fetched$channels |>
    dplyr::mutate(kept = purrr::map_int(channel, \(ch) sum(items$via == ch)))
  summary <- summarize_run(items, channels, window, dry_run = opts$dry_run,
                           title = "News ingest", feed_file = "data/news.yml")
  write_utf8(summary, "_news_summary.md")
  cat(enc2utf8(summary), sep = "\n")

  if (opts$dry_run) {
    write_utf8(if (nrow(items) > 0) items_to_yaml(items) else "[]", "_news_preview.yml")
    cli::cli_alert_info("Dry run: nothing written to {opts$data_dir}/. Preview in _news_preview.yml")
  } else {
    append_feed(items, news_path, window$to)
    append_ledger(items, ledger_path, window$to)
    cli::cli_alert_success("Appended {nrow(items)} item{?s} to {news_path}")
  }
  set_gh_output("new_news", nrow(items))

  if (all(!is.na(channels$error))) {
    cli::cli_alert_danger("All news channels failed.")
    quit(status = 1)
  }
  invisible(items)
}

if (sys.nframe() == 0L) news_main()
