# Build the Quarto listing data (Feed page + home page) from approved items.

# One item -> listing entry (fields used by the _templates/*.ejs files).
listing_entry <- function(item) {
  entry <- list(
    title = item$title,
    date = item$published_date,
    categories = as.list(item$tags[[1]]),
    url = item$url,
    source = item$source,
    authors = item$authors,
    note = item$note,
    abstract = item$abstract,
    featured = item$featured,
    takeaway = item$takeaway,
    pubmed = if (!is.na(item$pmid)) paste0("https://pubmed.ncbi.nlm.nih.gov/", item$pmid, "/")
  )
  purrr::discard(entry, \(v) is.null(v) || (length(v) == 1 && is.na(v)))
}

# Approved items, newest first.
approved_items <- function(items) {
  items |>
    dplyr::filter(status == "approved") |>
    dplyr::arrange(dplyr::desc(published_date), title)
}

# Featured items (approved, with a `featured` date), most recently featured
# first. The home page shows the first few; the Featured page shows all.
featured_items <- function(items) {
  items |>
    dplyr::filter(status == "approved", !is.na(featured)) |>
    dplyr::arrange(dplyr::desc(featured), dplyr::desc(published_date), title)
}

# Write the listing YAML ("[]" when empty: Quarto needs an array).
write_feed_listing <- function(items, out_path) {
  entries <- purrr::map(seq_len(nrow(items)), \(i) listing_entry(items[i, ]))
  write_utf8(if (length(entries) == 0) "[]" else yaml::as.yaml(entries), out_path)
  invisible(out_path)
}
