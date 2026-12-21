# Shared ingest helpers (papers and news).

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
