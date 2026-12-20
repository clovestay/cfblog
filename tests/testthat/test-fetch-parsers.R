test_that("PubMed XML is parsed into item fields", {
  doc <- xml2::read_xml(test_path("fixtures", "pubmed.xml"))
  items <- parse_pubmed_xml(doc, max_authors = 2)

  expect_equal(nrow(items), 2)
  a <- items[1, ]
  expect_equal(a$pmid, "40000001")
  expect_equal(a$doi, "10.9999/synth.1")            # ArticleIdList beats ELocationID
  expect_equal(a$title, "Plasma cfDNA fragmentomics for early detection")
  expect_equal(a$authors, "Alpha AB, Beta C, et al.")
  expect_equal(a$source, "J Synth Tests")
  expect_equal(a$published_date, "2026-12-17")       # ArticleDate preferred
  expect_equal(a$abstract, "BACKGROUND: Synthetic background sentence. RESULTS: Synthetic results sentence.")
  expect_equal(a$url, "https://doi.org/10.9999/synth.1")

  b <- items[2, ]
  expect_true(is.na(b$doi))
  expect_equal(b$title, "Translated title about NIPT")
  expect_equal(b$source_type, "preprint")
  expect_equal(b$published_date, "2026-12-05")       # falls back to PubMed date, "Dec" month
  expect_equal(b$url, "https://pubmed.ncbi.nlm.nih.gov/40000002/")
})

test_that("preprint API records are converted and v2+ skipped", {
  raw <- jsonlite::fromJSON(test_path("fixtures", "preprints.json"))$collection
  items <- preprints_to_items(raw, "biorxiv", "genomics", max_authors = 6)

  expect_equal(nrow(items), 1)
  expect_equal(items$title, "Cell-free DNA methylation & tissue of origin")
  expect_equal(items$authors, "Alpha AB, Beta C, Gamma D, Delta E, Eps F, Zeta G, et al.")
  expect_equal(items$via, "biorxiv:genomics")
  expect_equal(items$url, "https://www.biorxiv.org/content/10.1101/2026.12.15.000001v1")

  all_versions <- preprints_to_items(raw, "biorxiv", "genomics", first_version_only = FALSE)
  expect_equal(nrow(all_versions), 2)
})
