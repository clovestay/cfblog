# Weekly newsletter: pick the week's content and build a Buttondown draft.

# Dates after `from` up to and including `to`: with from = to - days, weekly
# issues cover consecutive, non-overlapping weeks.
in_window <- function(dates, from, to) {
  d <- as.Date(substr(dates, 1, 10))
  !is.na(d) & d > from & d <= to
}

# Items featured in the window (by `featured` date), latest first.
week_featured <- function(items, from, to = today_utc()) {
  featured_items(items) |> dplyr::filter(in_window(featured, from, to))
}

# Approved items ingested in the window that aren't featured, newest first.
week_new_items <- function(items, from, to = today_utc(), exclude_ids = character()) {
  approved_items(items) |>
    dplyr::filter(in_window(ingested_date, from, to), !id %in% exclude_ids)
}

# YAML front matter of a .qmd file as a list (NULL if it has none).
read_front_matter <- function(path) {
  lines <- read_utf8(path)
  fences <- which(lines == "---")
  if (length(fences) < 2 || fences[1] != 1) return(NULL)
  yaml::yaml.load(paste(lines[(fences[1] + 1):(fences[2] - 1)], collapse = "\n"))
}

# Front matter of one post's index.qmd (title, description, date) + its URL.
read_post_meta <- function(path, site_url) {
  meta <- read_front_matter(path)
  if (is.null(meta)) return(NULL)
  slug <- basename(dirname(path))
  tibble::tibble(
    title = as.character(meta$title %||% slug),
    description = as.character(meta$description %||% NA_character_),
    date = as.character(meta$date %||% NA_character_),
    url = paste0(sub("/$", "", site_url), "/posts/", slug, "/")
  )
}

# Posts dated in the window (drafts skipped), newest first.
week_posts <- function(posts_dir, from, site_url, to = today_utc()) {
  paths <- list.files(posts_dir, pattern = "^index\\.qmd$", recursive = TRUE, full.names = TRUE)
  posts <- purrr::list_rbind(purrr::map(paths, \(p) read_post_meta(p, site_url)))
  if (nrow(posts) == 0) return(posts)
  posts |>
    dplyr::filter(in_window(date, from, to)) |>
    dplyr::arrange(dplyr::desc(date))
}

md_escape <- function(x) gsub("([\\[\\]])", "\\\\\\1", x, perl = TRUE)
md_link <- function(text, url) sprintf("[%s](%s)", md_escape(text), url)

# "Dec 25, 2026" without locale-dependent month names.
pretty_date <- function(date) {
  sprintf("%s %d, %s", month.abb[as.integer(format(date, "%m"))],
          as.integer(format(date, "%d")), format(date, "%Y"))
}

featured_block <- function(item, label) {
  meta <- paste(c(item$source, item$authors), collapse = " \u00b7 ")
  c(
    paste0("### ", md_link(item$title, item$url)),
    "", paste0("*", meta, "*"),
    if (!is.na(item$note)) c("", item$note),
    if (!is.na(item$takeaway)) c("", sprintf("> **%s:** %s", label, item$takeaway)),
    ""
  )
}

# "- [title](url) (source)" lines.
item_bullets <- function(items) {
  sprintf("- %s (%s)", purrr::map2_chr(items$title, items$url, md_link), items$source)
}

# Markdown body for the issue. `content` = list(featured, posts, new_items,
# news); `news` is optional.
newsletter_markdown <- function(content, config, site_url) {
  site <- sub("/$", "", site_url)
  featured <- content$featured
  posts <- content$posts
  new_items <- utils::head(content$new_items, config$max_new_items %||% 8)
  news <- utils::head(content$news %||% new_items[0, ], config$max_news_items %||% 5)

  c(
    trimws(config$intro), "",
    if (nrow(posts) > 0) c(
      "## New on the blog", "",
      purrr::pmap_chr(posts, \(title, description, date, url) {
        paste0("- ", md_link(title, url), if (!is.na(description)) paste0(": ", description) else "")
      }), ""
    ),
    if (nrow(featured) > 0) c(
      "## Featured this week", "",
      unlist(purrr::map(seq_len(nrow(featured)), \(i) featured_block(featured[i, ], config$takeaway_label)))
    ),
    if (nrow(new_items) > 0) c("## Also new in the feed", "", item_bullets(new_items), ""),
    if (nrow(news) > 0) c("## In the news", "", item_bullets(news), ""),
    trimws(config$outro), "",
    sprintf(
      "[Featured](%s/featured.html) \u00b7 [Feed](%s/feed.html) \u00b7 [News](%s/news.html) \u00b7 [Blog](%s/blog.html)",
      site, site, site, site
    )
  )
}

has_content <- function(content) {
  n_news <- if (is.null(content$news)) 0L else nrow(content$news)
  nrow(content$featured) + nrow(content$posts) + nrow(content$new_items) + n_news > 0
}

# Buttondown create-email request. status is ALWAYS "draft": the API default
# ("about_to_send") would email every subscriber immediately.
buttondown_draft_request <- function(subject, body, api_key, config) {
  httr2::request(config$buttondown$api_url) |>
    httr2::req_headers(
      Authorization = paste("Token", api_key),
      `X-API-Version` = config$buttondown$api_version,
      .redact = "Authorization"
    ) |>
    httr2::req_user_agent(USER_AGENT) |>
    httr2::req_body_json(list(subject = subject, body = body, status = "draft")) |>
    httr2::req_retry(max_tries = 3) |>
    httr2::req_timeout(60)
}
