# Run summary (console + Markdown used as the ingest PR body).

summarize_run <- function(items, channels, window, dry_run = FALSE, max_listed = 200,
                          title = "Feed ingest", feed_file = "data/feed.yml") {
  channel_rows <- purrr::pmap_chr(channels, \(channel, fetched, kept, error) {
    status <- if (is.na(error)) "ok" else paste("FAILED:", error)
    sprintf("| %s | %d | %d | %s |", channel, fetched, kept, gsub("[|\n]", " ", status))
  })
  tag_counts <- table(unlist(items$tags))
  tag_line <- if (length(tag_counts) == 0) "none" else
    paste(sprintf("%s (%d)", names(tag_counts), tag_counts), collapse = ", ")

  shown <- utils::head(items, max_listed)
  item_lines <- sprintf(
    "- [%s](%s) | %s | %s | %s",
    gsub("([\\[\\]])", "\\\\\\1", shown$title, perl = TRUE), shown$url, shown$source,
    shown$published_date, purrr::map_chr(shown$tags, \(t) paste0("`", t, "`", collapse = " "))
  )
  more <- if (nrow(items) > max_listed) sprintf("\n_...and %d more._", nrow(items) - max_listed)

  c(
    sprintf("## %s%s: %s", title, if (dry_run) " (dry run)" else "", format(window$to)),
    "",
    sprintf("Window %s to %s | **%d new item(s)** marked `pending`.", window$from, window$to, nrow(items)),
    "",
    sprintf("Review in `%s`: set `status: approved` or `rejected`, fix `tags`, add an optional `note`.", feed_file),
    "",
    "| Channel | Fetched | Kept after filters | Status |", "|---|---|---|---|",
    channel_rows,
    "",
    paste("**Tags:**", tag_line),
    "",
    if (nrow(items) > 0) c("### New items", "", item_lines, more)
  )
}
