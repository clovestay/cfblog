# PubMed via NCBI E-utilities: esearch (ids by entry date) + efetch (XML).
# Set ENTREZ_KEY for a higher rate limit (10/s instead of 3/s).

EUTILS <- "https://eutils.ncbi.nlm.nih.gov/entrez/eutils"

# Base request with tool name, optional API key, throttling and retries.
eutils_request <- function(endpoint) {
  key <- Sys.getenv("ENTREZ_KEY")
  req <- httr2::request(EUTILS) |>
    httr2::req_url_path_append(endpoint) |>
    httr2::req_url_query(tool = "cfblog") |>
    httr2::req_user_agent(USER_AGENT) |>
    httr2::req_throttle(rate = if (nzchar(key)) 8 else 2.5, realm = "eutils") |>
    httr2::req_retry(max_tries = 4) |>
    httr2::req_timeout(60)
  if (nzchar(key)) req <- httr2::req_url_query(req, api_key = key)
  req
}

# PMIDs entered into PubMed in the last `days` days matching `query`.
pubmed_search <- function(query, days, retmax = 1000) {
  res <- eutils_request("esearch.fcgi") |>
    httr2::req_url_query(
      db = "pubmed", term = query, datetype = "edat",
      reldate = days, retmax = retmax, retmode = "json"
    ) |>
    httr2::req_perform() |>
    httr2::resp_body_json()
  count <- as.integer(res$esearchresult$count)
  if (count > retmax) cli::cli_warn("PubMed returned {count} hits; only {retmax} fetched.")
  as.character(unlist(res$esearchresult$idlist))
}

# efetch XML for a batch of PMIDs (POST keeps long id lists out of the URL).
pubmed_fetch_xml <- function(pmids) {
  eutils_request("efetch.fcgi") |>
    httr2::req_body_form(db = "pubmed", id = paste(pmids, collapse = ","), retmode = "xml") |>
    httr2::req_perform() |>
    httr2::resp_body_xml()
}

# First match of an XPath as text (NA if absent).
xml_first_text <- function(node, xpath) {
  xml2::xml_text(xml2::xml_find_first(node, xpath))
}

# ISO date from a node with Year/Month/Day children (Month may be "Dec").
xml_iso_date <- function(node) {
  if (inherits(node, "xml_missing")) return(NA_character_)
  y <- xml_first_text(node, "./Year")
  m <- xml_first_text(node, "./Month")
  d <- xml_first_text(node, "./Day")
  if (is.na(y) || is.na(m) || is.na(d)) return(NA_character_)
  m_num <- suppressWarnings(as.integer(m))
  if (is.na(m_num)) m_num <- match(tolower(substr(m, 1, 3)), tolower(month.abb))
  sprintf("%s-%02d-%02d", y, m_num, as.integer(d))
}

# Authors as "Last FI" (or collective name).
pubmed_authors <- function(article, max_authors) {
  authors <- xml2::xml_find_all(article, ".//AuthorList/Author")
  names <- purrr::map_chr(authors, \(a) {
    collective <- xml_first_text(a, "./CollectiveName")
    if (!is.na(collective)) return(collective)
    paste(xml_first_text(a, "./LastName"), xml_first_text(a, "./Initials") %|% "") |>
      stringr::str_trim()
  })
  format_authors(names, max_authors)
}

# Structured abstracts keep their section labels ("Methods: ...").
pubmed_abstract <- function(article) {
  parts <- xml2::xml_find_all(article, ".//Abstract/AbstractText")
  if (length(parts) == 0) return(NA_character_)
  labels <- xml2::xml_attr(parts, "Label")
  text <- xml2::xml_text(parts)
  clean_text(paste(ifelse(is.na(labels), text, paste0(labels, ": ", text)), collapse = " "))
}

# One <PubmedArticle> -> one-row tibble of partial item fields.
parse_pubmed_article <- function(article, max_authors = 6) {
  pmid <- xml_first_text(article, ".//MedlineCitation/PMID")
  doi <- normalize_doi(
    xml_first_text(article, ".//PubmedData/ArticleIdList/ArticleId[@IdType='doi']") %|%
      xml_first_text(article, ".//Article/ELocationID[@EIdType='doi']")
  )
  pub_types <- xml2::xml_text(xml2::xml_find_all(article, ".//PublicationType"))
  # Prefer the electronic publication date; fall back to the PubMed entry date.
  date <- xml_iso_date(xml2::xml_find_first(article, ".//Article/ArticleDate")) %|%
    xml_iso_date(xml2::xml_find_first(article, ".//History/PubMedPubDate[@PubStatus='pubmed']"))

  tibble::tibble(
    doi = doi,
    pmid = pmid,
    # Translated titles are bracketed in PubMed: "[Original title]."
    title = stringr::str_replace(
      clean_text(xml_first_text(article, ".//Article/ArticleTitle")), "^\\[(.*)\\]\\.?$", "\\1"
    ),
    authors = pubmed_authors(article, max_authors),
    source = xml_first_text(article, ".//Journal/ISOAbbreviation") %|%
      xml_first_text(article, ".//Journal/Title"),
    source_type = if ("Preprint" %in% pub_types) "preprint" else "journal",
    via = "pubmed",
    url = if (!is.na(doi)) paste0("https://doi.org/", doi) else
      paste0("https://pubmed.ncbi.nlm.nih.gov/", pmid, "/"),
    published_date = date,
    abstract = pubmed_abstract(article),
    pub_types = paste(pub_types, collapse = "; ")  # transient: filter_quality()
  )
}

# Parse a whole efetch document.
parse_pubmed_xml <- function(doc, max_authors = 6) {
  xml2::xml_find_all(doc, "//PubmedArticle") |>
    purrr::map(\(a) parse_pubmed_article(a, max_authors)) |>
    purrr::list_rbind()
}

# Search + fetch in batches of 200.
fetch_pubmed <- function(config, days) {
  pmids <- pubmed_search(config$pubmed$query, days, config$pubmed$retmax %||% 1000)
  if (length(pmids) == 0) return(NULL)
  split(pmids, ceiling(seq_along(pmids) / 200)) |>
    purrr::map(\(batch) parse_pubmed_xml(pubmed_fetch_xml(batch), config$max_authors %||% 6)) |>
    purrr::list_rbind()
}
