#!/usr/bin/env Rscript
# Ingest new feed items from bioRxiv/medRxiv and PubMed.
# Run from the project root:
#   Rscript scripts/ingest.R --dry-run
#   Rscript scripts/ingest.R [--days=N] [--source=all|preprints|pubmed]
#                            [--data-dir=data] [--config=config/ingest.yml]

source("R/utils.R")
load_pipeline("R")

USAGE <- "Usage: Rscript scripts/ingest.R [--dry-run] [--days=N] [--source=all|preprints|pubmed] [--data-dir=DIR] [--config=FILE]"

# Minimal --flag / --key=value parser (no extra dependency).
parse_args <- function(args) {
  opts <- list(dry_run = FALSE, days = NULL, source = "all",
               data_dir = "data", config = "config/ingest.yml", help = FALSE)
  for (arg in args) {
    key <- sub("^--([^=]+).*$", "\\1", arg)
    value <- if (grepl("=", arg)) sub("^[^=]+=", "", arg) else NA
    switch(key,
      "dry-run" = opts$dry_run <- TRUE,
      "help" = opts$help <- TRUE,
      "days" = opts$days <- as.integer(value),
      "source" = opts$source <- value,
      "data-dir" = opts$data_dir <- value,
      "config" = opts$config <- value,
      cli::cli_abort(c("Unknown argument {.arg {arg}}.", i = USAGE))
    )
  }
  opts
}

# Named list of zero-argument fetch functions, one per channel.
# PubMed comes first so journal versions win over preprints in dedupe_batch().
build_channels <- function(config, window, source = "all") {
  pubmed <- list(pubmed = \() fetch_pubmed(config, window$days))

  specs <- purrr::imap(config$preprints$servers, \(categories, server) {
    purrr::map(categories, \(category) list(server = server, category = category))
  }) |> purrr::list_flatten() |> unname()
  preprints <- purrr::map(specs, \(s) \() fetch_preprints(s$server, s$category, window$from, window$to, config))
  names(preprints) <- purrr::map_chr(specs, \(s) paste0(s$server, ":", s$category))

  switch(source,
    all = c(pubmed, preprints),
    pubmed = pubmed,
    preprints = preprints,
    cli::cli_abort("--source must be all, preprints, or pubmed.")
  )
}

# Run each channel, isolating failures so one bad source doesn't stop the rest.
run_channels <- function(channels) {
  results <- purrr::imap(channels, \(fetch, name) {
    cli::cli_inform("Fetching {name}")
    tryCatch(
      list(items = dplyr::bind_rows(empty_fetched(), fetch()), error = NA_character_),
      error = \(e) {
        cli::cli_alert_danger("{name} failed: {conditionMessage(e)}")
        list(items = empty_fetched(), error = conditionMessage(e))
      }
    )
  })
  list(
    items = purrr::list_rbind(c(list(empty_fetched()), unname(purrr::map(results, "items")))),
    channels = tibble::tibble(
      channel = names(results),
      fetched = purrr::map_int(results, \(r) nrow(r$items)),
      error = purrr::map_chr(results, "error")
    )
  )
}

# Expose a value to later GitHub Actions steps (no-op locally).
set_gh_output <- function(name, value) {
  out <- Sys.getenv("GITHUB_OUTPUT")
  if (nzchar(out)) cat(sprintf("%s=%s\n", name, value), file = out, append = TRUE)
}

ingest_main <- function(args = commandArgs(trailingOnly = TRUE)) {
  opts <- parse_args(args)
  if (opts$help) return(cat(USAGE, "\n"))

  config <- yaml::read_yaml(opts$config)
  feed_path <- file.path(opts$data_dir, "feed.yml")
  ledger_path <- file.path(opts$data_dir, "seen.csv")
  days <- opts$days %||% config$lookback_days %||% 7
  window <- list(to = today_utc(), days = days, from = today_utc() - days)

  fetched <- run_channels(build_channels(config, window, opts$source))

  # Known = ledger + anything already in feed.yml (e.g. items added by hand).
  existing <- read_feed(feed_path)
  known <- dplyr::bind_rows(
    read_ledger(ledger_path),
    tibble::tibble(id = existing$id, doi = existing$doi, title_key = title_key(existing$title))
  )

  items <- fetched$items |>
    filter_keywords(config$keywords) |>
    finalize_items(window$to) |>
    dedupe_batch() |>
    drop_seen(known) |>
    triage_items(config)

  problems <- validate_items(items, config$tags$vocabulary)
  if (nrow(problems) > 0) {
    print(problems, n = Inf)
    cli::cli_abort("New items failed validation (pipeline bug).")
  }

  channels <- fetched$channels |>
    dplyr::mutate(kept = purrr::map_int(channel, \(ch) sum(items$via == ch)))
  summary <- summarize_run(items, channels, window, dry_run = opts$dry_run)
  write_utf8(summary, "_ingest_summary.md")
  cat(enc2utf8(summary), sep = "\n")

  if (opts$dry_run) {
    write_utf8(if (nrow(items) > 0) items_to_yaml(items) else "[]", "_ingest_preview.yml")
    cli::cli_alert_info("Dry run: nothing written to {opts$data_dir}/. Preview in _ingest_preview.yml")
  } else {
    append_feed(items, feed_path, window$to)
    append_ledger(items, ledger_path, window$to)
    cli::cli_alert_success("Appended {nrow(items)} item{?s} to {feed_path}")
  }
  set_gh_output("new_items", nrow(items))

  if (all(!is.na(channels$error))) {
    cli::cli_alert_danger("All channels failed.")
    quit(status = 1)
  }
  invisible(items)
}

if (sys.nframe() == 0L) ingest_main()
