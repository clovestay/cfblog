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
