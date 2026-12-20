# Load pipeline functions and the real config for all tests.
# Run from the project root: Rscript -e 'testthat::test_dir("tests/testthat")'
root <- normalizePath(testthat::test_path("..", ".."))
source(file.path(root, "R", "utils.R"))
load_pipeline(file.path(root, "R"))
CONFIG <- yaml::read_yaml(file.path(root, "config", "ingest.yml"))
VOCAB <- CONFIG$tags$vocabulary

# Minimal fetched-items tibble for tests.
fake_fetched <- function(title, abstract = NA_character_, doi = NA_character_,
                         pmid = NA_character_, via = "pubmed") {
  n <- length(title)
  tibble::tibble(
    doi = rep_len(doi, n), pmid = rep_len(pmid, n), title = title,
    authors = "Doe J", source = "Test J", source_type = "journal", via = via,
    url = "https://example.org/x", published_date = "2026-12-18",
    abstract = rep_len(abstract, n)
  )
}
