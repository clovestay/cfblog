test_that("keyword filter keeps on-topic items (title or abstract)", {
  items <- fake_fetched(
    c("ctDNA after surgery", "Mouse brain atlas", "A study", "NIPT in twins"),
    abstract = c(NA, "Neurons.", "We profiled cell-free RNA in plasma.", NA)
  )
  kept <- filter_keywords(items, CONFIG$keywords)
  expect_equal(kept$title, c("ctDNA after surgery", "A study", "NIPT in twins"))
})

test_that("dedupe_batch drops repeated DOIs and titles, keeping the first", {
  items <- fake_fetched(
    c("Same paper", "Same Paper!", "Other", "Third"),
    doi = c("10.1/a", "10.1/b", "10.1/a", NA),
    via = c("pubmed", "biorxiv:genomics", "pubmed", "pubmed")
  )
  out <- dedupe_batch(items)
  expect_equal(out$title, c("Same paper", "Third"))
  expect_equal(out$via[1], "pubmed")
})

test_that("drop_seen matches ledger by id, doi or title", {
  items <- finalize_items(fake_fetched(c("New one", "Seen by doi", "Seen by title"),
                                       doi = c("10.1/new", "10.1/old", "10.1/other")))
  ledger <- tibble::tibble(id = "x", doi = "10.1/old", title_key = title_key("seen BY title"))
  expect_equal(drop_seen(items, ledger)$title, "New one")
})

test_that("source_in matches names case-insensitively and patterns; empty matches nothing", {
  lst <- list(sources = list("Anal Chem"), patterns = list("^Nat "))
  expect_equal(source_in(c("anal chem", "Nat Med", "Nature", NA), lst), c(TRUE, TRUE, FALSE, FALSE))
  expect_equal(source_in(c("Anything", NA), list()), c(FALSE, FALSE))
  expect_equal(matches_some("text", list()), FALSE)
})

test_that("filter_quality drops errata, case reports, low-tier reviews, tech, peripheral mentions", {
  on_topic <- "Plasma cfDNA and ctDNA were sequenced; cfDNA levels tracked relapse."
  x <- fake_fetched(
    c("ctDNA after surgery in colon cancer",                      # keep: research
      "Correction: ctDNA after surgery in colon cancer",          # erratum (title)
      "ctDNA dynamics in a patient",                              # Case Reports type
      "ctDNA in breast cancer: a narrative review",               # review, weak journal
      "Circulating tumor DNA in lung cancer: current evidence",   # review wording, top journal
      "Electrochemical biosensor for ctDNA detection",            # tech title
      "ctDNA assay in plasma",                                    # tech journal
      "Immune checkpoint resistance in gastric cancer",           # peripheral mention
      "cfDNA in canine lymphoma"),                                # veterinary
    abstract = c(on_topic, on_topic, on_topic, on_topic, on_topic, on_topic, on_topic,
                 "Reviews resistance mechanisms; ctDNA is briefly discussed.", on_topic)
  )
  x$pub_types <- c("Journal Article", "Journal Article", "Case Reports", "Review", NA,
                   "Journal Article", "Journal Article", "Review", "Journal Article")
  x$source <- c("Test J", "Test J", "Test J", "Front Oncol", "Nat Rev Clin Oncol",
                "Test J", "Anal Chem", "Nat Rev Clin Oncol", "Test J")
  kept <- filter_quality(x, CONFIG$quality, CONFIG$keywords)
  expect_equal(kept$title, c("ctDNA after surgery in colon cancer",
                             "Circulating tumor DNA in lung cancer: current evidence"))
  expect_equal(nrow(filter_quality(x, NULL, CONFIG$keywords)), nrow(x))   # no config: no-op
})

test_that("preprints without publication types are filtered on title and relevance only", {
  x <- fake_fetched(c("ctDNA in early breast cancer", "A review of chemotherapy"),
                    abstract = c("ctDNA.", "Chemotherapy outcomes; ctDNA mentioned once."), via = "medrxiv:oncology")
  x$pub_types <- NA_character_
  expect_equal(filter_quality(x, CONFIG$quality, CONFIG$keywords)$title, "ctDNA in early breast cancer")
})

test_that("known_items combines both feeds and both ledgers", {
  dir <- withr::local_tempdir()
  paper <- finalize_items(fake_fetched("ctDNA paper", doi = "10.1/p"), as.Date("2026-12-20"))
  news <- finalize_items(fake_fetched("ctDNA news story", via = "rss:t"), as.Date("2026-12-20"))
  append_feed(paper, file.path(dir, "feed.yml"))
  append_ledger(news, file.path(dir, "news_seen.csv"))
  known <- known_items(dir)
  expect_true(all(c(paper$id, news$id) %in% known$id))
  later <- finalize_items(fake_fetched(c("ctDNA news story", "fresh"), via = "pubmed"), as.Date("2026-12-21"))
  expect_equal(drop_seen(later, known)$title, "fresh")   # the news story isn't re-added as a paper
})
