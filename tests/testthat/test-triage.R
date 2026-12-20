tag_of <- function(title, abstract = NA_character_) {
  items <- finalize_items(fake_fetched(title, abstract))
  triage_items(items, CONFIG)$tags[[1]]
}

test_that("rules assign one or more vocabulary tags", {
  expect_setequal(tag_of("ctDNA methylation for MRD in colorectal cancer"),
                  c("cancer/MRD", "fragmentomics/methylation"))
  expect_equal(tag_of("Donor-derived cell-free DNA after kidney transplantation"), "transplant")
  expect_equal(tag_of("cfDNA screening in pregnancy"), "prenatal")
  expect_equal(tag_of("Microbial cell-free DNA in sepsis"), "infectious disease")
  expect_equal(tag_of("Plasma cfRNA atlas"), "cfRNA")
})

test_that("title-only rules ignore the abstract", {
  expect_false("methods/technology" %in% tag_of("cfDNA in pregnancy", "We used a novel assay."))
  expect_true("methods/technology" %in% tag_of("A novel assay for cfDNA in pregnancy"))
})

test_that("unmatched items get the fallback tag", {
  expect_equal(tag_of("Nasal cell-free DNA in rhinosinusitis"), "other")
})

test_that("triage method dispatch and tag checks", {
  items <- finalize_items(fake_fetched("cfDNA"))
  bad_method <- modifyList(CONFIG, list(triage = list(method = "magic")))
  expect_error(triage_items(items, bad_method), "Unknown triage method")
  llm <- modifyList(CONFIG, list(triage = list(method = "llm")))
  expect_error(triage_items(items, llm), "not implemented")
  expect_error(check_tags(list("nope"), VOCAB), "unknown tags")
})
