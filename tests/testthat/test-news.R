NEWS_CONFIG <- list(google_news = list(keyword_filter = FALSE), exclude_sources = list())

test_that("rss_date parses RFC 822 dates without locale", {
  expect_equal(rss_date(c("Fri, 18 Dec 2026 14:00:00 GMT", "Mon, 2 Nov 2026 09:30:00 +0000", "junk")),
               c("2026-12-18", "2026-11-02", NA))
})

test_that("Google News items: publisher from <source>, suffix stripped, no summary", {
  doc <- xml2::read_xml(test_path("fixtures", "googlenews.xml"))
  items <- parse_rss_items(doc, via = "googlenews:test", google = TRUE)
  expect_equal(nrow(items), 2)
  expect_equal(items$title[1], "Synthetic ctDNA Assay Clears Regulatory Milestone")
  expect_equal(items$source[1], "Example Trade News")
  expect_equal(items$source_type[1], "news")
  expect_true(all(is.na(items$abstract)))
  expect_equal(items$published_date, c("2026-12-18", "2026-11-02"))
  expect_named(items, FETCH_FIELDS, ignore.order = TRUE)
})

test_that("publisher RSS items keep author and cleaned summary", {
  doc <- xml2::read_xml(test_path("fixtures", "news-rss.xml"))
  items <- parse_rss_items(doc, via = "rss:test")
  expect_equal(items$source, rep("Example Health Daily", 2))
  expect_equal(items$authors[1], "Jane Roe")
  expect_equal(items$abstract[1], "A synthetic summary about cell-free DNA screening & payers.")
})

test_that("filter_news applies window, exclusions, and keywords to RSS only", {
  g <- parse_rss_items(xml2::read_xml(test_path("fixtures", "googlenews.xml")), "googlenews:t", google = TRUE)
  r <- parse_rss_items(xml2::read_xml(test_path("fixtures", "news-rss.xml")), "rss:t")
  kept <- filter_news(dplyr::bind_rows(g, r), as.Date("2026-12-14"), NEWS_CONFIG, CONFIG$keywords)
  expect_setequal(kept$title, c("Synthetic ctDNA Assay Clears Regulatory Milestone",
                                "Hospitals weigh cell-free DNA screening costs"))
  excl <- NEWS_CONFIG
  excl$exclude_sources <- list("Example Trade News")
  expect_false("Synthetic ctDNA Assay Clears Regulatory Milestone" %in%
                 filter_news(dplyr::bind_rows(g, r), as.Date("2026-12-14"), excl, CONFIG$keywords)$title)
})

test_that("source allowlist matches names and patterns, and only filters Google", {
  allow <- list(sources = list("STAT", "Example Trade News"), patterns = list("universit", "cancer (center|institute)"))
  expect_equal(source_allowed(c("stat", " STAT ", "Statnews", "Goteborgs universitet",
                                "Dana-Farber Cancer Institute", "TradingView", NA), allow),
               c(TRUE, TRUE, FALSE, TRUE, TRUE, FALSE, FALSE))
  expect_true(all(source_allowed(c("Anything", NA), list())))         # no allowlist = keep all
  expect_false(source_allowed("Anything", list(sources = list("STAT"))))  # names only

  g <- parse_rss_items(xml2::read_xml(test_path("fixtures", "googlenews.xml")), "googlenews:t", google = TRUE)
  r <- parse_rss_items(xml2::read_xml(test_path("fixtures", "news-rss.xml")), "rss:t")
  cfg <- NEWS_CONFIG
  cfg$google_news$allowed <- list(sources = list("Some Other Outlet"))
  kept <- filter_news(dplyr::bind_rows(g, r), as.Date("2026-12-14"), cfg, CONFIG$keywords)
  expect_equal(kept$title, "Hospitals weigh cell-free DNA screening costs")   # RSS item unaffected
})

test_that("news items finalize, triage and validate like papers", {
  g <- parse_rss_items(xml2::read_xml(test_path("fixtures", "googlenews.xml")), "googlenews:t", google = TRUE)
  items <- finalize_items(g[1, ], as.Date("2026-12-19")) |> triage_items(CONFIG)
  expect_match(items$id, "^title:")
  expect_true(length(items$tags[[1]]) >= 1)
  expect_equal(nrow(validate_items(items, VOCAB)), 0)
})
