# Keyword filtering and de-duplication.

# TRUE where text matches any of the regex patterns (case-insensitive).
matches_any <- function(text, patterns) {
  combined <- paste0("(?:", patterns, ")", collapse = "|")
  stringr::str_detect(text, stringr::regex(combined, ignore_case = TRUE))
}

# Text used for matching: title + abstract.
item_text <- function(items) {
  paste(items$title, dplyr::coalesce(items$abstract, ""))
}

# Keep items whose title/abstract mention at least one keyword.
filter_keywords <- function(items, patterns) {
  items[matches_any(item_text(items), patterns), ]
}

# Drop duplicates within a batch: first by DOI, then by normalized title.
# Earlier rows win, so put preferred sources (e.g. PubMed) first.
dedupe_batch <- function(items) {
  key <- title_key(items$title)
  dup_doi <- !is.na(items$doi) & duplicated(items$doi)
  dup_title <- !is.na(key) & duplicated(key)
  items[!(dup_doi | dup_title), ]
}

# Drop items already recorded in the seen ledger (by id, DOI, or title).
drop_seen <- function(items, ledger) {
  key <- title_key(items$title)
  seen <- items$id %in% ledger$id |
    (!is.na(items$doi) & items$doi %in% ledger$doi) |
    (!is.na(key) & key %in% ledger$title_key)
  items[!seen, ]
}
