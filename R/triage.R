# Tagging ("triage"). Rule-based today; LLM hook below.
#
# Every triage method takes the items tibble + full config and returns the
# same tibble with `tags` filled: a list column of character vectors, each a
# non-empty subset of config$tags$vocabulary. triage_items() enforces that.

triage_items <- function(items, config) {
  method <- config$triage$method %||% "rules"
  triaged <- switch(method,
    rules = triage_rules(items, config$tags),
    llm = triage_llm(items, config),
    cli::cli_abort("Unknown triage method {.val {method}} (use rules or llm).")
  )
  check_tags(triaged$tags, config$tags$vocabulary)
  triaged
}

# Rules match title + abstract by default; `field: title` restricts a rule to
# the title (useful for broad terms that appear in most abstracts).
rule_hits <- function(rule, items) {
  text <- if (identical(rule$field, "title")) items$title else item_text(items)
  stringr::str_detect(dplyr::coalesce(text, ""), stringr::regex(rule$pattern, ignore_case = TRUE))
}

# Every matching rule adds its tag; items with no match get the fallback.
triage_rules <- function(items, tag_config) {
  fallback <- tag_config$fallback %||% "other"
  hits <- purrr::map(tag_config$rules, \(r) rule_hits(r, items))
  rule_tags <- purrr::map_chr(tag_config$rules, "tag")
  items$tags <- purrr::map(seq_len(nrow(items)), \(i) {
    tags <- unique(rule_tags[purrr::map_lgl(hits, \(h) h[[i]])])
    if (length(tags) == 0) fallback else tags
  })
  items
}

# LLM HOOK -------------------------------------------------------------------
# To implement: send title + abstract (batched) to a model with the tag
# vocabulary and ask for tags as JSON; parse, keep only vocabulary terms, and
# fall back to triage_rules() for any item the model fails on. Read the API
# key from an env var supplied as a GitHub Actions secret. The function may
# also add fields (e.g. a relevance score) as long as validate_items() passes,
# or drop clearly off-topic items. Then set `triage: method: llm` in config.
triage_llm <- function(items, config) {
  cli::cli_abort(c(
    "LLM triage is not implemented yet.",
    i = "Set {.code triage: method: rules} in config/ingest.yml."
  ))
}

# Fail loudly if a triage method returns tags outside the vocabulary.
check_tags <- function(tags, vocabulary) {
  bad <- setdiff(unlist(tags), vocabulary)
  empty <- sum(lengths(tags) == 0)
  if (length(bad) > 0) cli::cli_abort("Triage produced unknown tags: {.val {bad}}.")
  if (empty > 0) cli::cli_abort("Triage left {empty} item{?s} without tags.")
  invisible(TRUE)
}
