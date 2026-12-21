NL_CONFIG <- list(
  days = 7, subject = "Weekly: {date}", takeaway_label = "Clove", max_new_items = 2,
  intro = "Intro.", outro = "Outro.",
  buttondown = list(api_url = "https://api.buttondown.com/v1/emails", api_version = "2026-11-10")
)

week_items <- function() {
  items <- finalize_items(fake_fetched(c("Old paper", "Featured [MRD] paper", "New paper"),
                                       doi = c("10.1/a", "10.1/b", "10.1/c")),
                          as.Date("2026-12-18"))
  items$ingested_date <- c("2026-12-01", "2026-12-18", "2026-12-18")
  items$status <- "approved"
  items$tags <- list("cancer/MRD", "cancer/MRD", "cfRNA")
  items$featured[2] <- "2026-12-19"
  items$takeaway[2] <- "Worth reading."
  items
}

test_that("the week's featured and new items are selected without overlap", {
  items <- week_items()
  from <- as.Date("2026-12-13")
  to <- as.Date("2026-12-20")
  featured <- week_featured(items, from, to)
  expect_equal(featured$title, "Featured [MRD] paper")
  new <- week_new_items(items, from, to, exclude_ids = featured$id)
  expect_equal(new$title, "New paper")            # old one is outside the window
  # A window that ends before the items were ingested/featured selects nothing.
  expect_equal(nrow(week_featured(items, as.Date("2026-11-25"), as.Date("2026-12-02"))), 0)
  expect_equal(week_new_items(items, as.Date("2026-11-25"), as.Date("2026-12-02"))$title, "Old paper")
})

test_that("consecutive weekly windows don't overlap", {
  mondays <- as.Date(c("2026-12-14", "2026-12-21"))
  dates <- c("2026-12-14", "2026-12-15", "2026-12-21")   # featured on Mondays + a Tuesday
  first <- in_window(dates, mondays[1] - 7, mondays[1])
  second <- in_window(dates, mondays[2] - 7, mondays[2])
  expect_equal(first, c(TRUE, FALSE, FALSE))
  expect_equal(second, c(FALSE, TRUE, TRUE))
})

test_that("markdown has sections, escaped links and the takeaway", {
  items <- week_items()
  content <- list(featured = week_featured(items, as.Date("2026-12-13"), as.Date("2026-12-20")),
                  posts = tibble::tibble(title = "Post", description = NA_character_,
                                         date = "2026-12-19", url = "https://x.org/posts/p/"),
                  new_items = items[3, ])
  md <- newsletter_markdown(content, NL_CONFIG, "https://x.org/")
  expect_true("## Featured this week" %in% md)
  expect_true(any(grepl("Featured \\[MRD\\] paper", md, fixed = TRUE)))
  expect_true(any(grepl("^> \\*\\*Clove:\\*\\* Worth reading\\.$", md)))
  expect_true("- [Post](https://x.org/posts/p/)" %in% md)
  expect_false(grepl("^---", md[1]))               # Buttondown rejects front matter
})

test_that("news gets its own capped section and counts as content", {
  items <- week_items()
  news <- items[c(3, 3), ]
  news$title <- c("News one", "News two")
  news$source <- "STAT"
  base <- list(featured = items[0, ], posts = tibble::tibble(), new_items = items[0, ])
  base$posts <- tibble::tibble(title = character(), description = character(),
                               date = character(), url = character())
  expect_false(has_content(base))                  # news is optional
  content <- c(base, list(news = news))
  expect_true(has_content(content))
  md <- newsletter_markdown(content, utils::modifyList(NL_CONFIG, list(max_news_items = 1)), "https://x.org")
  expect_true("## In the news" %in% md)
  expect_true(any(grepl("News one", md)))
  expect_false(any(grepl("News two", md)))         # capped
  expect_false("## Also new in the feed" %in% md)
  expect_true(any(grepl("(https://x.org/news.html)", md, fixed = TRUE)))
})

test_that("Buttondown request always saves a draft", {
  req <- buttondown_draft_request("S", "B", "secret-key", NL_CONFIG)
  expect_equal(req$body$data$status, "draft")
  expect_equal(req$body$data$subject, "S")
  expect_equal(req$url, "https://api.buttondown.com/v1/emails")
  expect_equal(req$headers$`X-API-Version`, "2026-11-10")
})

test_that("post front matter is read and dated posts are filtered", {
  dir <- withr::local_tempdir()
  dir.create(file.path(dir, "2026-12-19-new"))
  dir.create(file.path(dir, "2026-11-01-old"))
  write_utf8(c("---", 'title: "New"', 'date: "2026-12-19"', "---", "Body"), file.path(dir, "2026-12-19-new", "index.qmd"))
  write_utf8(c("---", 'title: "Old"', 'date: "2026-11-01"', "---"), file.path(dir, "2026-11-01-old", "index.qmd"))
  posts <- week_posts(dir, as.Date("2026-12-13"), "https://x.org", as.Date("2026-12-20"))
  expect_equal(posts$title, "New")
  expect_equal(posts$url, "https://x.org/posts/2026-12-19-new/")
})

test_that("pretty_date is locale-independent", {
  expect_equal(pretty_date(as.Date("2026-12-05")), "Dec 5, 2026")
})
