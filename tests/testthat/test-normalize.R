test_that("normalize_doi strips prefixes and lowercases", {
  expect_equal(
    normalize_doi(c("https://doi.org/10.1/ABC", "doi: 10.1/X", " 10.1/y ", "", NA)),
    c("10.1/abc", "10.1/x", "10.1/y", NA, NA)
  )
})

test_that("title_key ignores case, punctuation and HTML", {
  expect_equal(title_key("Plasma <i>cfDNA</i>: a test!"), title_key("plasma cfDNA - A TEST"))
})

test_that("clean_text decodes entities and squishes whitespace", {
  expect_equal(clean_text("  A &amp; <b>B</b>\n C "), "A & B C")
  expect_true(is.na(clean_text("  ")))
})

test_that("make_id prefers doi, then pmid, then title hash", {
  ids <- make_id(c("10.1/a", NA, NA), c("1", "2", NA), c("t", "t", "Some title"))
  expect_equal(ids[1:2], c("doi:10.1/a", "pmid:2"))
  expect_match(ids[3], "^title:[0-9a-f]{12}$")
})

test_that("authors are formatted and truncated", {
  expect_equal(preprint_author_names("Alpha, A. B.; Beta, C.; Group X"), c("Alpha AB", "Beta C", "Group X"))
  expect_equal(format_authors(letters[1:3], max = 2), "a, b, et al.")
  expect_true(is.na(format_authors(character())))
})

test_that("finalize_items fills the full schema", {
  items <- finalize_items(fake_fetched("cfDNA title", doi = "10.1/a"), as.Date("2026-12-19"))
  expect_named(items, FEED_FIELDS)
  expect_equal(items$status, "pending")
  expect_equal(items$ingested_date, "2026-12-19")
  expect_equal(nrow(finalize_items(empty_fetched())), 0)
})
