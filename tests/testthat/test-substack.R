POST_URL <- "https://haystack.blog/posts/2027-01-05-roundup/"

substack_fixture <- function() {
  substack_html(test_path("fixtures", "rendered_post.html"), POST_URL)
}

test_that("post_paths accepts a folder, a slug, or an index.qmd path", {
  for (post in c("posts/2027-01-05-roundup", "posts/2027-01-05-roundup/",
                 "2027-01-05-roundup", "posts/2027-01-05-roundup/index.qmd")) {
    p <- post_paths(post, "https://haystack.blog/")
    expect_equal(p$slug, "2027-01-05-roundup")
    expect_equal(p$html, file.path("_site", "posts", "2027-01-05-roundup", "index.html"))
    expect_equal(p$url, POST_URL)
  }
})

test_that("substack_html keeps the body and drops site chrome", {
  html <- substack_fixture()$html
  expect_match(html, "New MRD data")
  expect_match(html, "<strong>big</strong>")
  expect_no_match(html, "Weekly roundup")      # title goes in Substack's title field
  expect_no_match(html, "Haystack</nav>")
  expect_no_match(html, "<script|<!--|anchorjs|<button")
  expect_no_match(html, "class=|data-anchor-id")
  expect_no_match(html, "iframe|substack.com/embed")   # Substack adds its own signup
})

test_that("takeaways become blockquotes and keep their text", {
  html <- substack_fixture()$html
  expect_match(html, "<blockquote>\\s*<p><strong>Clove:</strong> ctDNA \u201cworks\u201d here \u2014 mostly.</p>\\s*</blockquote>")
  expect_no_match(html, "takeaway")
})

test_that("links and images become absolute; external and mailto links are kept", {
  html <- substack_fixture()$html
  expect_match(html, 'href="https://haystack.blog/feed.html"', fixed = TRUE)
  expect_match(html, 'src="https://haystack.blog/posts/2027-01-05-roundup/plot.png"', fixed = TRUE)
  expect_match(html, 'href="https://doi.org/10.1/x"', fixed = TRUE)
  expect_match(html, 'href="mailto:clove@haystack.blog"', fixed = TRUE)
})

test_that("a closing line links back to the original post", {
  html <- substack_fixture()$html
  expect_match(html, sprintf('Originally published on <a href="%s">Haystack</a>.', POST_URL), fixed = TRUE)
  expect_match(html, "<hr>\\s*<p><em>Originally")
})

test_that("plain-text fallback has one block per paragraph and bullets", {
  text <- substack_fixture()$text
  expect_match(text, "^New MRD data")
  expect_match(text, "\n\n- First point\n\n- Second point\n\n", fixed = TRUE)
  expect_match(text, "Clove: ctDNA")
  expect_no_match(text, "Copy")
})

test_that("preview page escapes the title", {
  page <- substack_preview_page("A & B <c>", NA_character_, "<p>x</p>")
  expect_true(any(grepl("<h1>A &amp; B &lt;c&gt;</h1>", page, fixed = TRUE)))
})
