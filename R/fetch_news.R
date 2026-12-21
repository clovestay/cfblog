# News: Google News search RSS + open publisher RSS feeds.

GOOGLE_NEWS_RSS <- "https://news.google.com/rss/search"

# Fetch and parse one RSS document.
fetch_rss_xml <- function(url, query = list()) {
  httr2::request(url) |>
    httr2::req_url_query(!!!query) |>
    httr2::req_user_agent(USER_AGENT) |>
    httr2::req_throttle(rate = 1, realm = httr2::url_parse(url)$hostname) |>
    httr2::req_retry(max_tries = 3) |>
    httr2::req_timeout(30) |>
    httr2::req_perform() |>
    httr2::resp_body_string() |>
    xml2::read_xml()
}

# "Wed, 16 Dec 2026 08:00:00 GMT" -> "2026-12-16" (locale-independent).
rss_date <- function(x) {
  m <- stringr::str_match(x, "(\\d{1,2})\\s+([A-Za-z]{3})[A-Za-z]*\\.?\\s+(\\d{4})")
  month <- match(tolower(m[, 3]), tolower(month.abb))
  out <- sprintf("%s-%02d-%02d", m[, 4], month, as.integer(m[, 2]))
  out[is.na(month)] <- NA_character_
  out
}

# Google News headlines end in " - Publisher"; drop that suffix.
strip_publisher <- function(title, source) {
  suffix <- paste0(" - ", source)
  has <- !is.na(source) & endsWith(title, suffix)
  title[has] <- substr(title[has], 1, nchar(title[has]) - nchar(suffix[has]))
  title
}

node_text <- function(nodes, xpath) {
  out <- xml2::xml_text(xml2::xml_find_first(nodes, xpath))
  out[!is.na(out) & !nzchar(trimws(out))] <- NA_character_
  out
}

# RSS <item>s -> partial news items (finalize_items() adds the rest).
# google = TRUE: publisher from <source>, title suffix stripped, no summary
# (Google's <description> only repeats the headline as links).
parse_rss_items <- function(doc, via, google = FALSE, max_authors = 3) {
  nodes <- xml2::xml_find_all(doc, "//item")
  if (length(nodes) == 0) return(NULL)
  channel <- clean_text(xml2::xml_text(xml2::xml_find_first(doc, "//channel/title")))
  source <- dplyr::coalesce(clean_text(node_text(nodes, "./source")), channel)
  title <- clean_text(node_text(nodes, "./title"))
  if (google) title <- strip_publisher(title, source)
  creators <- node_text(nodes, "./*[local-name()='creator']")

  tibble::tibble(
    doi = NA_character_,
    pmid = NA_character_,
    title = title,
    authors = purrr::map_chr(creators, \(a) {
      if (is.na(a)) NA_character_ else format_authors(trimws(strsplit(a, ",| and ")[[1]]), max_authors)
    }),
    source = source,
    source_type = "news",
    via = via,
    url = trimws(node_text(nodes, "./link")),
    published_date = rss_date(node_text(nodes, "./pubDate")),
    abstract = if (google) NA_character_ else stringr::str_trunc(clean_text(node_text(nodes, "./description")), 600)
  ) |>
    dplyr::filter(!is.na(title), !is.na(url))
}

fetch_google_news <- function(query, label, days, config) {
  params <- c(list(q = paste0(query, " when:", days, "d")), config$google_news$params)
  fetch_rss_xml(GOOGLE_NEWS_RSS, params) |>
    parse_rss_items(via = paste0("googlenews:", label), google = TRUE, max_authors = config$max_authors %||% 3)
}

fetch_news_feed <- function(url, label, config) {
  fetch_rss_xml(url) |>
    parse_rss_items(via = paste0("rss:", label), max_authors = config$max_authors %||% 3)
}

# Named list of zero-argument fetchers, Google News first.
build_news_channels <- function(config, days) {
  google <- purrr::map(config$google_news$queries, \(q) \() fetch_google_news(q$q, q$label, days, config))
  names(google) <- paste0("googlenews:", purrr::map_chr(config$google_news$queries, "label"))
  rss <- purrr::map(config$rss, \(f) \() fetch_news_feed(f$url, f$label, config))
  names(rss) <- paste0("rss:", purrr::map_chr(config$rss, "label"))
  c(google, rss)
}

# TRUE for publishers on the allowlist: a case-insensitive exact name in
# `sources`, or a match to one of the regexes in `patterns`. An empty
# allowlist allows everything.
source_allowed <- function(source, allowlist) {
  names <- tolower(trimws(unlist(allowlist$sources)))
  patterns <- unlist(allowlist$patterns)
  if (length(names) == 0 && length(patterns) == 0) return(rep(TRUE, length(source)))
  src <- trimws(dplyr::coalesce(source, ""))
  by_name <- tolower(src) %in% names
  # matches_any() with no patterns would match everything.
  by_pattern <- if (length(patterns) > 0) matches_any(src, patterns) else FALSE
  by_name | by_pattern
}

# Window, publisher exclusions, then per channel type: Google News items must
# come from an allowed publisher (google_news$allowed) and, if
# google_news$keyword_filter is true, match the keywords; RSS items (feeds are
# hand-picked) must always match the keywords.
filter_news <- function(items, from, news_config, keywords) {
  items <- items |>
    dplyr::filter(!is.na(published_date), as.Date(published_date) >= from,
                  !source %in% unlist(news_config$exclude_sources))
  is_google <- startsWith(items$via, "googlenews:")
  allowed <- !is_google | source_allowed(items$source, news_config$google_news$allowed)
  needs_match <- !is_google | isTRUE(news_config$google_news$keyword_filter)
  items[allowed & (!needs_match | matches_any(item_text(items), keywords)), ]
}
