# Schema checks for feed items. Returns a tibble of problems (empty = OK).

problem <- function(id, message) tibble::tibble(id = id, problem = message)

# Field-level checks on a parsed items tibble.
validate_items <- function(items, vocabulary) {
  if (nrow(items) == 0) return(problem(character(), character()))
  id <- dplyr::coalesce(items$id, paste0("<row ", seq_len(nrow(items)), ">"))
  is_date <- function(x) !is.na(x) & grepl("^\\d{4}-\\d{2}-\\d{2}$", x) &
    !is.na(suppressWarnings(as.Date(x, optional = TRUE)))

  required <- c("id", "title", "url", "source", "source_type",
                "published_date", "ingested_date", "status")
  missing <- purrr::map(required, \(f) {
    bad <- is.na(items[[f]]) | !nzchar(items[[f]])
    problem(id[bad], rep(paste("missing", f), sum(bad)))
  })

  tag_problems <- purrr::map2(id, items$tags, \(i, t) {
    msgs <- c(
      if (length(t) == 0) "no tags",
      if (length(setdiff(t, vocabulary)) > 0)
        paste("unknown tag(s):", paste(setdiff(t, vocabulary), collapse = ", "))
    )
    problem(rep(i, length(msgs)), msgs)
  })

  checks <- list(
    list(duplicated(items$id) & !is.na(items$id), "duplicate id"),
    list(!is.na(items$status) & !items$status %in% STATUSES,
         paste("status must be one of", paste(STATUSES, collapse = "/"))),
    list(!is.na(items$source_type) & !items$source_type %in% SOURCE_TYPES,
         paste("source_type must be one of", paste(SOURCE_TYPES, collapse = "/"))),
    list(!is.na(items$published_date) & !is_date(items$published_date), "published_date not YYYY-MM-DD"),
    list(!is.na(items$ingested_date) & !is_date(items$ingested_date), "ingested_date not YYYY-MM-DD"),
    list(!is.na(items$featured) & !is_date(items$featured), "featured not YYYY-MM-DD"),
    list(!is.na(items$featured) & items$status %in% c("pending", "rejected"), "featured item must be approved"),
    list(!is.na(items$note) & grepl("^\\s*feature(d)?\\s*$", items$note, ignore.case = TRUE),
         "note says 'feature': set featured: \"YYYY-MM-DD\" instead (notes are shown publicly)"),
    list(!is.na(items$url) & !grepl("^https?://", items$url), "url must start with http(s)://")
  )
  flagged <- purrr::map(checks, \(chk) problem(id[chk[[1]]], rep(chk[[2]], sum(chk[[1]]))))

  dplyr::bind_rows(missing, tag_problems, flagged)
}

# Whole-file check: YAML structure, unknown field names (typos), then fields.
validate_feed_file <- function(path, vocabulary) {
  raw <- tryCatch(read_feed_raw(path), error = \(e) e)
  if (inherits(raw, "error")) return(problem("<file>", paste("YAML parse error:", conditionMessage(raw))))
  if (length(raw) > 0 && (!is.list(raw) || !is.null(names(raw)))) {
    return(problem("<file>", "top level must be a YAML list of items"))
  }
  not_map <- which(!purrr::map_lgl(raw, \(x) is.list(x) && !is.null(names(x))))
  if (length(not_map) > 0) return(problem(paste0("<item ", not_map, ">"), "item is not a mapping"))

  unknown <- purrr::map(raw, \(x) {
    extra <- setdiff(names(x), FEED_FIELDS)
    problem(rep(x$id %||% "<no id>", length(extra)), paste("unknown field:", extra))
  })
  dplyr::bind_rows(unknown, validate_items(read_feed(path), vocabulary))
}
