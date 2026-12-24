# Cross-posting to Substack. Substack has no official publishing API, so a
# rendered post (_site/posts/<slug>/index.html) is turned into clean HTML to
# paste into Substack's editor: body only, takeaway boxes as blockquotes,
# absolute links and image URLs, and a closing link to the original post.
# Used by scripts/substack_copy.R.

# Slug, source, rendered file and public URL for a post folder (also accepts
# the slug alone or the path to its index.qmd).
post_paths <- function(post, site_url, posts_dir = "posts", site_dir = "_site") {
  if (grepl("\\.qmd$", post)) post <- dirname(post)
  slug <- basename(post)
  list(
    slug = slug,
    qmd = file.path(posts_dir, slug, "index.qmd"),
    html = file.path(site_dir, posts_dir, slug, "index.html"),
    url = paste0(sub("/$", "", site_url), "/", posts_dir, "/", slug, "/")
  )
}

# XPath test for an element having a class.
xp_class <- function(cls) {
  sprintf("contains(concat(' ', normalize-space(@class), ' '), ' %s ')", cls)
}

# The post body: #quarto-content minus the title block, scripts, comments,
# heading anchors and the site's signup embed (Substack adds its own).
post_body <- function(doc) {
  body <- xml2::xml_find_first(doc, "//*[@id='quarto-content']")
  if (inherits(body, "xml_missing")) {
    cli::cli_abort("No {.code #quarto-content} element: is this a rendered Quarto page?")
  }
  junk <- paste(
    ".//script", ".//style", ".//comment()", ".//button", ".//iframe",
    ".//*[@id='title-block-header']",
    sprintf(".//*[%s]", xp_class("anchorjs-link")),
    sprintf(".//*[%s]", xp_class("post-subscribe")),
    sep = " | "
  )
  xml2::xml_remove(xml2::xml_find_all(body, junk))
  body
}

# Takeaway boxes (::: takeaway in a post) become blockquotes, which Substack
# keeps as quotes.
takeaways_to_quotes <- function(body) {
  boxes <- xml2::xml_find_all(body, sprintf(".//div[%s]", xp_class("takeaway")))
  xml2::xml_name(boxes) <- "blockquote"
  body
}

# Relative links and image paths -> absolute URLs on the live site.
absolutize_urls <- function(body, base_url) {
  for (attr in c("href", "src")) {
    nodes <- xml2::xml_find_all(body, sprintf(".//*[@%s]", attr))
    values <- xml2::xml_attr(nodes, attr)
    xml2::xml_set_attr(nodes, attr, xml2::url_absolute(values, base_url))
  }
  body
}

# Drop Quarto's classes and data attributes (Substack ignores them anyway).
strip_attributes <- function(body) {
  nodes <- xml2::xml_find_all(body, ".//*")
  for (node in nodes) {
    attrs <- names(xml2::xml_attrs(node))
    for (a in attrs[attrs %in% c("class", "style") | startsWith(attrs, "data-")]) {
      xml2::xml_set_attr(node, a, NULL)
    }
  }
  body
}

# Escape text for use inside HTML.
html_escape <- function(x) {
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  x <- gsub(">", "&gt;", x, fixed = TRUE)
  gsub("\"", "&quot;", x, fixed = TRUE)
}

# Closing line linking back to the original post.
append_origin <- function(body, url, site_name = "Haystack") {
  xml2::xml_add_child(body, "hr")
  line <- sprintf(
    "<p><em>Originally published on <a href=\"%s\">%s</a>.</em></p>",
    html_escape(url), html_escape(site_name)
  )
  xml2::xml_add_child(body, xml2::read_xml(line))
  body
}

# Inner HTML of the cleaned body as one string.
body_html <- function(body) {
  paste(vapply(xml2::xml_children(body), as.character, character(1)), collapse = "\n")
}

# Plain-text fallback for the clipboard: one block per paragraph/heading/item.
body_text <- function(body) {
  blocks <- xml2::xml_find_all(
    body, ".//h1 | .//h2 | .//h3 | .//h4 | .//p | .//li[not(p)] | .//figcaption"
  )
  text <- trimws(gsub("\\s+", " ", xml2::xml_text(blocks)))
  bullet <- xml2::xml_name(blocks) == "li"
  text[bullet] <- paste("-", text[bullet])
  paste(text[nzchar(text)], collapse = "\n\n")
}

# Whole conversion: rendered post file -> list(html, text).
substack_html <- function(html_path, url, site_name = "Haystack") {
  doc <- xml2::read_html(html_path, encoding = "UTF-8")
  body <- post_body(doc) |>
    takeaways_to_quotes() |>
    absolutize_urls(url) |>
    strip_attributes() |>
    append_origin(url, site_name)
  list(html = body_html(body), text = body_text(body))
}

# Standalone page for previewing (and copying from a browser by hand).
substack_preview_page <- function(title, subtitle, html) {
  c(
    "<!doctype html>", "<html><head><meta charset=\"utf-8\">",
    sprintf("<title>%s</title>", html_escape(title)),
    "<style>body{max-width:40rem;margin:2rem auto;padding:0 1rem;font:17px/1.6 Georgia,serif}",
    "blockquote{border-left:3px solid #2f6f5e;margin:1rem 0;padding:.25rem 1rem}</style>",
    "</head><body>",
    sprintf("<h1>%s</h1>", html_escape(title)),
    if (!is.na(subtitle)) sprintf("<p><em>%s</em></p>", html_escape(subtitle)),
    "<hr>", html, "</body></html>"
  )
}

# Put HTML (with a plain-text fallback) on the macOS clipboard, so pasting
# into a browser keeps headings, bold, links and lists. Returns FALSE where
# that isn't possible (not macOS, or osascript failed).
copy_rich_clipboard <- function(html, text) {
  if (Sys.info()[["sysname"]] != "Darwin") return(FALSE)
  html_file <- tempfile(fileext = ".html")
  text_file <- tempfile(fileext = ".txt")
  on.exit(unlink(c(html_file, text_file)))
  # The charset meta keeps curly quotes and dashes intact when pasted.
  write_utf8(paste0("<meta charset=\"utf-8\">", html), html_file)
  write_utf8(text, text_file)
  js <- paste(
    "function run(argv) {",
    "  ObjC.import('AppKit');",
    "  const read = p => $.NSString.stringWithContentsOfFileEncodingError(p, $.NSUTF8StringEncoding, null);",
    "  const pb = $.NSPasteboard.generalPasteboard;",
    "  pb.clearContents;",
    "  pb.setStringForType(read(argv[0]), $.NSPasteboardTypeHTML);",
    "  pb.setStringForType(read(argv[1]), $.NSPasteboardTypeString);",
    "  return 'ok';",
    "}",
    sep = "\n"
  )
  out <- suppressWarnings(system2(
    "osascript", c("-l", "JavaScript", "-e", shQuote(js), html_file, text_file),
    stdout = TRUE, stderr = TRUE
  ))
  identical(trimws(out), "ok")
}
