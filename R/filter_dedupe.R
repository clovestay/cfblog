# Keyword filtering and de-duplication.

# TRUE where text matches any of the regex patterns (case-insensitive).
matches_any <- function(text, patterns) {
  combined <- paste0("(?:", patterns, ")", collapse = "|")
  stringr::str_detect(text, stringr::regex(combined, ignore_case = TRUE))
}

# Like matches_any(), but an empty pattern list matches nothing.
matches_some <- function(text, patterns) {
  patterns <- unlist(patterns)
  if (length(patterns) == 0) return(rep(FALSE, length(text)))
  matches_any(dplyr::coalesce(text, ""), patterns)
}

# Number of keyword matches in each text.
count_matches <- function(text, patterns) {
  combined <- paste0("(?:", unlist(patterns), ")", collapse = "|")
  stringr::str_count(dplyr::coalesce(text, ""), stringr::regex(combined, ignore_case = TRUE))
}

# TRUE where a journal/publisher is on a list: list(sources = exact names,
# case-insensitive; patterns = regexes). An empty list matches nothing.
source_in <- function(source, list) {
  src <- trimws(dplyr::coalesce(source, ""))
  tolower(src) %in% tolower(trimws(unlist(list$sources))) | matches_some(src, list$patterns)
}

# Text used for matching: title + abstract.
item_text <- function(items) {
  paste(items$title, dplyr::coalesce(items$abstract, ""))
}

# Keep items whose title/abstract mention at least one keyword.
filter_keywords <- function(items, patterns) {
  items[matches_any(item_text(items), patterns), ]
}

# Quality filters (config$quality, see config/ingest.yml). Needs the
# transient `pub_types` column ("; "-joined PubMed publication types; NA for
# preprints), so run it before finalize_items(). Drops:
#   - publication types in drop_types and titles matching drop_titles
#     (errata, retractions, case reports, news, ...)
#   - reviews/editorials (reviews$types, or review wording per reviews$titles)
#     unless the journal is in reviews$journals
#   - journals in exclude$journals and titles matching exclude$titles
#     (biosensor/nanomaterial assay work, veterinary)
#   - items where cell-free terms are peripheral: no keyword in the title and
#     fewer than min_abstract_mentions keyword matches in the abstract
filter_quality <- function(items, quality, keywords) {
  if (is.null(quality) || nrow(items) == 0) return(items)
  types <- strsplit(dplyr::coalesce(items$pub_types, ""), "; ", fixed = TRUE)
  has_type <- function(set) purrr::map_lgl(types, \(t) any(t %in% unlist(set)))

  dropped <- has_type(quality$drop_types) | matches_some(items$title, quality$drop_titles)
  review <- has_type(quality$reviews$types) | matches_some(items$title, quality$reviews$titles)
  limited <- review & !source_in(items$source, quality$reviews$journals)
  excluded <- source_in(items$source, quality$exclude$journals) |
    matches_some(items$title, quality$exclude$titles)
  relevant <- matches_some(items$title, keywords) |
    count_matches(items$abstract, keywords) >= (quality$min_abstract_mentions %||% 1)
  items[!dropped & !limited & !excluded & relevant, ]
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
