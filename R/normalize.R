# Normalization: text cleanup, DOIs, title keys, ids, authors, schema.

# Strip HTML tags, decode common entities, collapse whitespace.
clean_text <- function(x) {
  x |>
    stringr::str_replace_all("<[^>]+>", " ") |>
    stringr::str_replace_all(c(
      "&amp;" = "&", "&lt;" = "<", "&gt;" = ">",
      "&quot;" = "\"", "&#0?39;" = "'", "&nbsp;" = " "
    )) |>
    stringr::str_squish() |>
    dplyr::na_if("")
}

# Lowercase DOI without resolver prefix; NA when missing.
normalize_doi <- function(x) {
  x |>
    stringr::str_trim() |>
    stringr::str_to_lower() |>
    stringr::str_remove("^(https?://(dx\\.)?doi\\.org/|doi:\\s*)") |>
    dplyr::na_if("")
}

# Title reduced to lowercase alphanumerics, for fuzzy-ish duplicate matching.
title_key <- function(x) {
  x |>
    clean_text() |>
    stringr::str_to_lower() |>
    stringr::str_remove_all("[^[:alnum:]]") |>
    dplyr::na_if("")
}

# Stable item id: doi:<doi>, else pmid:<pmid>, else title:<hash>.
make_id <- function(doi, pmid, title) {
  title_hash <- substr(purrr::map_chr(title_key(title), rlang::hash), 1, 12)
  dplyr::case_when(
    !is.na(doi) ~ paste0("doi:", doi),
    !is.na(pmid) ~ paste0("pmid:", pmid),
    .default = paste0("title:", title_hash)
  )
}

# "A, B, C, et al." from a character vector of names.
format_authors <- function(names, max = 6) {
  names <- names[!is.na(names) & nzchar(names)]
  if (length(names) == 0) return(NA_character_)
  shown <- paste(utils::head(names, max), collapse = ", ")
  if (length(names) > max) paste0(shown, ", et al.") else shown
}

# bioRxiv API authors "Last, F. M.; Other, A." -> c("Last FM", "Other A").
preprint_author_names <- function(x) {
  if (is.na(x) || !nzchar(x)) return(character())
  parts <- stringr::str_squish(stringr::str_split_1(x, ";"))
  parts <- parts[nzchar(parts)]
  last <- stringr::str_trim(stringr::str_extract(parts, "^[^,]+"))
  initials <- stringr::str_remove_all(stringr::str_extract(parts, "(?<=,).*$"), "[^[:alpha:]]")
  ifelse(is.na(initials) | !nzchar(initials), last, paste(last, initials))
}

# Fill in derived/default fields so items match the canonical schema.
finalize_items <- function(items, ingested = today_utc()) {
  if (nrow(items) == 0) return(empty_items())
  items |>
    dplyr::mutate(
      id = make_id(doi, pmid, title),
      ingested_date = format(ingested),
      tags = purrr::map(seq_len(dplyr::n()), \(i) character()),
      status = "pending",
      note = NA_character_,
      featured = NA_character_,
      takeaway = NA_character_
    ) |>
    dplyr::select(dplyr::all_of(FEED_FIELDS))
}
