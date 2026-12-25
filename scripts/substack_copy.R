#!/usr/bin/env Rscript
# Copy a rendered blog post for pasting into Substack (no publishing API).
# Run from the project root, after rendering (and ideally deploying) the post:
#   quarto render posts/2027-01-05-roundup/index.qmd
#   Rscript scripts/substack_copy.R posts/2027-01-05-roundup [--no-copy] [--offline]
# Prints the title/subtitle for Substack's fields, copies the body as rich
# text (macOS), and writes _substack_preview.html.

source("R/utils.R")
load_pipeline("R")

USAGE <- "Usage: Rscript scripts/substack_copy.R posts/<slug> [--no-copy] [--offline]"
PREVIEW_FILE <- "_substack_preview.html"

parse_substack_args <- function(args) {
  opts <- list(post = NULL, copy = TRUE, offline = FALSE, help = FALSE)
  for (arg in args) {
    if (!startsWith(arg, "--")) {
      opts$post <- arg
      next
    }
    switch(arg,
      "--no-copy" = opts$copy <- FALSE,
      "--offline" = opts$offline <- TRUE,
      "--help" = opts$help <- TRUE,
      cli::cli_abort(c("Unknown argument {.arg {arg}}.", i = USAGE))
    )
  }
  opts
}

# Is the post live? Substack fetches pasted images from their URLs.
post_is_live <- function(url) {
  resp <- tryCatch(
    httr2::request(url) |>
      httr2::req_method("HEAD") |>
      httr2::req_timeout(10) |>
      httr2::req_error(is_error = \(r) FALSE) |>
      httr2::req_perform(),
    error = function(e) NULL
  )
  !is.null(resp) && httr2::resp_status(resp) == 200
}

substack_main <- function(args = commandArgs(trailingOnly = TRUE)) {
  opts <- parse_substack_args(args)
  if (opts$help || is.null(opts$post)) return(cat(USAGE, "\n"))

  site_url <- read_yaml_utf8("_quarto.yml")$website$`site-url`
  paths <- post_paths(opts$post, site_url)
  if (!file.exists(paths$qmd)) cli::cli_abort("No post at {.file {paths$qmd}}.")
  if (!file.exists(paths$html)) {
    cli::cli_abort(c("{.file {paths$html}} doesn't exist.", i = "Render it first: {.code quarto render {paths$qmd}}"))
  }
  if (file.mtime(paths$qmd) > file.mtime(paths$html)) {
    cli::cli_alert_warning("{.file {paths$qmd}} changed after it was rendered; re-render to include the edits.")
  }

  meta <- read_front_matter(paths$qmd)
  if (!"roundup" %in% unlist(meta$categories)) {
    cli::cli_alert_info("Not in the {.val roundup} category (copying anyway).")
  }
  if (!opts$offline && !post_is_live(paths$url)) {
    cli::cli_alert_warning("{.url {paths$url}} isn't live yet: images and the link back won't work in Substack until it deploys.")
  }

  title <- as.character(meta$title %||% paths$slug)
  subtitle <- as.character(meta$description %||% NA_character_)
  out <- substack_html(paths$html, paths$url)
  write_utf8(substack_preview_page(title, subtitle, out$html), PREVIEW_FILE)

  cli::cli_h2("Substack fields")
  cli::cli_text("{.strong Title:} {title}")
  cli::cli_text("{.strong Subtitle:} {subtitle %|% '(none; set description in the post)'}")
  cli::cli_rule()
  if (opts$copy && copy_rich_clipboard(out$html, out$text)) {
    cli::cli_alert_success("Post body copied. Paste it into a new Substack post (Cmd+V).")
  } else {
    cli::cli_alert_info("Open {.file {PREVIEW_FILE}} in a browser, select the body, and copy it from there.")
  }
  cli::cli_alert_info("Preview: {.file {PREVIEW_FILE}}")
}

if (sys.nframe() == 0L) substack_main()
