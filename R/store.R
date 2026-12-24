# Reading/appending data/feed.yml and the data/seen.csv ledger.
# feed.yml is append-only for the bot: existing text (and the owner's edits
# and comments) is never rewritten.

# One raw YAML item (named list) -> one-row tibble in schema order.
item_row <- function(raw) {
  scalars <- purrr::map(rlang::set_names(SCALAR_FIELDS), \(f) {
    v <- raw[[f]]
    if (is.null(v) || length(v) == 0) NA_character_ else as.character(v[[1]])
  })
  tibble::as_tibble(c(scalars, list(tags = list(as.character(unlist(raw$tags))))))[FEED_FIELDS]
}

read_feed_raw <- function(path) {
  if (!file.exists(path)) return(list())
  read_yaml_utf8(path) %||% list()
}

read_feed <- function(path) {
  raw <- read_feed_raw(path)
  if (length(raw) == 0) return(empty_items())
  purrr::list_rbind(purrr::map(raw, item_row))
}

# Force double quotes when emitting (keeps dates/ids as strings in any parser).
quoted <- function(x) {
  attr(x, "quoted") <- TRUE
  x
}

# One-row tibble -> named list ready for yaml::as.yaml (NA -> null).
item_to_yaml_list <- function(item) {
  purrr::map(rlang::set_names(FEED_FIELDS), \(f) {
    v <- item[[f]][[1]]
    if (f == "tags") return(as.list(v))
    if (is.na(v)) return(NULL)
    if (f == "status") v else quoted(v)
  })
}

items_to_yaml <- function(items) {
  rows <- purrr::map(seq_len(nrow(items)), \(i) item_to_yaml_list(items[i, ]))
  yaml::as.yaml(rows, indent.mapping.sequence = TRUE)
}

# Append items to feed.yml under a dated comment header.
append_feed <- function(items, path, date = today_utc()) {
  if (nrow(items) == 0) return(invisible(path))
  existing <- if (file.exists(path)) read_utf8(path) else character()
  header <- sprintf("\n# --- ingested %s: %d item(s) ---", format(date), nrow(items))
  write_utf8(c(existing, header, sub("\n$", "", items_to_yaml(items))), path)
  invisible(path)
}

read_ledger <- function(path) {
  if (!file.exists(path)) {
    return(tibble::tibble(id = character(), doi = character(),
                          title_key = character(), first_seen = character()))
  }
  readr::read_csv(path, col_types = readr::cols(.default = "c"))
}

# Everything already seen, in either feed (papers and news) and both ledgers,
# so a paper isn't added again as news or vice versa. Also covers items added
# to a feed by hand.
known_items <- function(data_dir) {
  files <- file.path(data_dir, c("feed.yml", "news.yml"))
  existing <- dplyr::bind_rows(purrr::map(files, read_feed))
  dplyr::bind_rows(
    read_ledger(file.path(data_dir, "seen.csv")),
    read_ledger(file.path(data_dir, "news_seen.csv")),
    tibble::tibble(id = existing$id, doi = existing$doi, title_key = title_key(existing$title))
  )
}

append_ledger <- function(items, path, date = today_utc()) {
  rows <- tibble::tibble(
    id = items$id, doi = items$doi,
    title_key = title_key(items$title), first_seen = format(date)
  )
  readr::write_csv(rows, path, append = file.exists(path), na = "")
  invisible(path)
}
