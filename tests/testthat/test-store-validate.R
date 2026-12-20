sample_items <- function() {
  items <- finalize_items(fake_fetched(c("cfDNA one", "Na\u00efve ctDNA two"), doi = c("10.1/a", "10.1/b")),
                          as.Date("2026-12-19"))
  items$tags <- list("cancer/MRD", c("cancer/MRD", "cfRNA"))
  items
}

test_that("append_feed preserves existing text and round-trips", {
  path <- withr::local_tempfile(fileext = ".yml")
  writeLines(c("# owner comment", "- id: \"doi:10.1/old\"", "  title: \"Old\""), path)
  append_feed(sample_items(), path, as.Date("2026-12-19"))

  lines <- read_utf8(path)
  expect_equal(lines[1:3], c("# owner comment", "- id: \"doi:10.1/old\"", "  title: \"Old\""))
  expect_true(any(grepl("^# --- ingested 2026-12-19: 2 item", lines)))

  back <- read_feed(path)
  expect_equal(nrow(back), 3)
  expect_equal(back$tags[[2]], "cancer/MRD")          # single tag stays a list
  expect_equal(back$title[3], "Na\u00efve ctDNA two")   # UTF-8 survives
  expect_true(is.na(back$note[2]))                   # NA written as null
  expect_equal(back$published_date[2], "2026-12-18")
})

test_that("ledger appends without repeating the header", {
  path <- withr::local_tempfile(fileext = ".csv")
  writeLines("id,doi,title_key,first_seen", path)
  append_ledger(sample_items(), path, as.Date("2026-12-19"))
  append_ledger(sample_items()[1, ], path, as.Date("2026-12-20"))
  ledger <- read_ledger(path)
  expect_equal(nrow(ledger), 3)
  expect_equal(ledger$first_seen, c("2026-12-19", "2026-12-19", "2026-12-20"))
})

test_that("validate_items flags bad status, tags, dates and duplicates", {
  items <- sample_items()
  expect_equal(nrow(validate_items(items, VOCAB)), 0)

  items$status[1] <- "aproved"
  items$tags[[2]] <- c("cancer", "cfRNA")
  items$published_date[2] <- "18/12/2026"
  items$id[2] <- items$id[1]
  problems <- validate_items(items, VOCAB)$problem
  expect_true(any(grepl("status must be", problems)))
  expect_true(any(grepl("unknown tag", problems)))
  expect_true(any(grepl("published_date", problems)))
  expect_true(any(grepl("duplicate id", problems)))
})

test_that("validate_feed_file catches typos in field names", {
  path <- withr::local_tempfile(fileext = ".yml")
  append_feed(sample_items(), path)
  write_utf8(sub("^  status:", "  stauts:", read_utf8(path)), path)
  problems <- validate_feed_file(path, VOCAB)$problem
  expect_true(any(grepl("unknown field: stauts", problems)))
  expect_true(any(grepl("missing status", problems)))
})

test_that("empty or comment-only feed is valid", {
  path <- withr::local_tempfile(fileext = ".yml")
  writeLines("# nothing yet", path)
  expect_equal(nrow(read_feed(path)), 0)
  expect_equal(nrow(validate_feed_file(path, VOCAB)), 0)
})

test_that("listing includes only approved items, newest first", {
  items <- sample_items()
  items$status <- c("approved", "pending")
  out <- withr::local_tempfile(fileext = ".yml")
  write_feed_listing(approved_items(items), out)
  listing <- read_yaml_utf8(out)
  expect_length(listing, 1)
  expect_equal(listing[[1]]$categories, "cancer/MRD")
  expect_null(listing[[1]]$note)
  # A single category must still be a YAML sequence (Quarto calls .join on it).
  expect_true(any(grepl("^\\s*- cancer/MRD$", read_utf8(out))))

  write_feed_listing(approved_items(items[0, ]), out)
  expect_equal(read_utf8(out), "[]")
})

test_that("featured must be a date on an approved item", {
  items <- sample_items()
  items$featured[1] <- "2026-12-20"
  problems <- validate_items(items, VOCAB)$problem
  expect_true(any(grepl("featured item must be approved", problems)))

  items$status[1] <- "approved"
  expect_equal(nrow(validate_items(items, VOCAB)), 0)
  items$featured[1] <- "this week"
  expect_true(any(grepl("featured not YYYY-MM-DD", validate_items(items, VOCAB)$problem)))
})

test_that("featured_items keeps approved featured items, latest first", {
  items <- sample_items()
  items$status <- "approved"
  expect_equal(nrow(featured_items(items)), 0)

  items$featured <- c("2026-12-13", "2026-12-20")
  expect_equal(featured_items(items)$id, items$id[2:1])

  items$status[2] <- "rejected"
  expect_equal(featured_items(items)$id, items$id[1])
})

test_that("takeaway reaches the listing and is omitted when empty", {
  items <- sample_items()
  items$status <- "approved"
  items$takeaway[1] <- "Fragment length beats depth for MRD calls."
  out <- withr::local_tempfile(fileext = ".yml")
  write_feed_listing(items, out)
  listing <- read_yaml_utf8(out)
  expect_equal(listing[[1]]$takeaway, "Fragment length beats depth for MRD calls.")
  expect_null(listing[[2]]$takeaway)
})

test_that("a note used as a feature flag is flagged", {
  items <- sample_items()
  items$note[1] <- "Feature"
  expect_true(any(grepl("note says 'feature'", validate_items(items, VOCAB)$problem)))
  items$note[1] <- "Featured in a news piece about MRD."
  expect_equal(nrow(validate_items(items, VOCAB)), 0)
})

test_that("existing items without a featured field read as NA", {
  path <- withr::local_tempfile(fileext = ".yml")
  writeLines(c("- id: \"doi:10.1/old\"", "  title: \"Old\"", "  status: approved"), path)
  expect_true(is.na(read_feed(path)$featured))
})
