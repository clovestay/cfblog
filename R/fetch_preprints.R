# bioRxiv / medRxiv via the "details" API (https://api.biorxiv.org/).
# One request returns up to 30 records; page with the cursor until `total`.

BIORXIV_API <- "https://api.biorxiv.org/details"

# One page of results for a server + category + date window.
fetch_preprint_page <- function(server, category, from, to, cursor = 0) {
  httr2::request(BIORXIV_API) |>
    httr2::req_url_path_append(server, format(from), format(to), cursor) |>
    httr2::req_url_query(category = category) |>
    httr2::req_user_agent(USER_AGENT) |>
    httr2::req_throttle(rate = 2, realm = "biorxiv") |>
    httr2::req_retry(max_tries = 4) |>
    httr2::req_timeout(60) |>
    httr2::req_perform() |>
    httr2::resp_body_json(simplifyVector = TRUE)
}

# All raw records for one category, following the cursor.
fetch_preprint_category <- function(server, category, from, to, max_pages = 200) {
  pages <- list()
  cursor <- 0
  for (i in seq_len(max_pages)) {
    page <- fetch_preprint_page(server, category, from, to, cursor)
    batch <- page$collection
    if (NROW(batch) == 0) break
    pages[[i]] <- tibble::as_tibble(batch)
    cursor <- cursor + nrow(batch)
    total <- suppressWarnings(as.integer(page$messages$total[1]))
    if (is.na(total) || cursor >= total) break
  }
  dplyr::bind_rows(pages)
}

# Raw API records -> partial items (finalize_items() adds the rest).
preprints_to_items <- function(raw, server, category, max_authors = 6,
                               first_version_only = TRUE) {
  if (NROW(raw) == 0) return(NULL)
  site <- tolower(server)
  raw |>
    dplyr::mutate(version = as.integer(version)) |>
    dplyr::filter(!first_version_only | version == 1L) |>
    dplyr::transmute(
      doi = normalize_doi(doi),
      pmid = NA_character_,
      title = clean_text(title),
      authors = purrr::map_chr(authors, \(a) format_authors(preprint_author_names(a), max_authors)),
      source = dplyr::if_else(site == "medrxiv", "medRxiv", "bioRxiv"),
      source_type = "preprint",
      via = paste0(site, ":", category),
      url = paste0("https://www.", site, ".org/content/", doi, "v", version),
      published_date = as.character(date),
      abstract = clean_text(abstract)
    )
}

# Fetch + convert one server/category channel.
fetch_preprints <- function(server, category, from, to, config) {
  fetch_preprint_category(server, category, from, to) |>
    preprints_to_items(
      server, category,
      max_authors = config$max_authors %||% 6,
      first_version_only = config$preprints$first_version_only %||% TRUE
    )
}
