# CLAUDE.md

Quarto website = blog + curated paper feed + news feed on cell-free DNA/RNA diagnostics
(liquid biopsy, ctDNA, cfRNA, NIPT, donor-derived cfDNA, microbial cfDNA,
fragmentomics, methylation). The owner does design and writing; Claude helps
with scaffolding, the ingestion pipeline, and CI.

## Status

- [x] Phase 1: Quarto scaffold, blog listing + RSS, placeholder Feed page, sample post, renv
- [x] Phase 2: ingestion pipeline (dry-run mode), Feed page listing, validation, tests
- [x] Phase 3: GitHub Actions (daily ingest -> rolling PR, deploy on main, PR validation)
- [x] News feed: Google News searches + open RSS -> data/news.yml, News page, home section

Work in phases and pause for review after each one.

Live site: https://haystack.blog/ (repo `clovestay/cfblog`; custom domain set in
the repo's Pages settings, DNS at GoDaddy: 4 GitHub A + 4 AAAA records on `@`,
`www` CNAME -> clovestay.github.io, HTTPS enforced). The old
clovestay.github.io/cfblog/ URLs redirect there. No CNAME file is needed
(Pages deploys via Actions).

## Stack (fixed)

- Quarto website (blog listing with categories and RSS)
- R for all scripting; **renv** for packages
- **httr2** against the bioRxiv/medRxiv details API and NCBI E-utilities
  (xml2 for PubMed XML); tidyRSS/rentrez are not used
- GitHub Actions for scheduled ingestion and deploy to GitHub Pages

## Conventions

- R: tidyverse style, small single-purpose functions, brief comments,
  explicit `pkg::fn()` calls (renv detects these). Native pipe `|>`.
- `R/` holds **function files only** (safe to source; tests source them all).
  `scripts/` holds CLI entry points; each starts with
  `source("R/utils.R"); load_pipeline("R")` and guards `main` with
  `if (sys.nframe() == 0L)`.
- Run everything from the project root.
- Keep R source ASCII-only (use `\u00b7`-style escapes). Read/write text with
  `read_utf8()` / `write_utf8()` / `read_yaml_utf8()` from `R/utils.R`:
  `yaml::read_yaml()` and plain `writeLines()` mangle UTF-8 under a C locale.
- **No front-end dependencies without asking the owner.** Use built-in Quarto
  features (listings, EJS templates, built-in search, list.js filtering).
  Google Fonts is owner-approved (via `_includes/google-fonts.html`).
- New R packages: use them via `pkg::` (or add to `_dependencies.R`), then
  `renv::snapshot()` and commit `renv.lock`.
- Keep this file updated whenever layout, commands, or conventions change.

## File layout

```
_quarto.yml              site config; render "*.qmd"; pre-render builds feed listing
index.qmd                home: one column; latest post, 2 latest featured, 5 newest feed items, 5 newest news
blog.qmd                 blog listing (custom template); tag filter; feeds blog.xml + blog-roundup.xml
feed.qmd                 Feed page: listing of approved items (custom template)
news.qmd                 News page: featured news (home-featured.ejs) + all approved news (feed-listing.ejs)
featured.qmd             Featured page: all featured items (same template, featured order)
newsletter.qmd           Newsletter page: Substack signup embed + Substack archive link (not in the nav)
about.qmd                About page (in the nav before Subscribe; title block hidden)
styles.scss              theme overrides (owner's); minimal .feed-* / .home-* layout rules; font variables
_includes/google-fonts.html  Google Fonts <link> tags, in every page's <head> (include-in-header)
_includes/subscribe.md   Substack signup embed (iframe; {{< include >}} on home, Featured, Newsletter)
images/                  site-wide images (owner's); share.png = 1200x630 link-preview image
llms.txt                 plain-text site map for AI tools (copied via project resources)
posts/_metadata.yml      post defaults (author, freeze: true, post-subscribe filter)
_filters/post-subscribe.lua  appends the Substack signup embed to every post (opt out: subscribe: false)
posts/YYYY-MM-DD-slug/index.qmd
_templates/feed-listing.ejs  Feed item template (keep listing-* classes: search uses them)
_templates/post-listing.ejs  Blog page item template
_templates/home-*.ejs    home page slots: home-post, home-featured, home-feed
config/ingest.yml        sources, PubMed query, lookback, keyword regexes, tag rules
config/news.yml          news sources (Google News queries, RSS feeds), lookback, exclusions
config/newsletter.yml    weekly draft window, subject, intro/outro, Buttondown API settings
data/feed.yml            canonical feed items (bot appends; owner edits)
data/seen.csv            append-only ledger: id, doi, title_key, first_seen
data/news.yml            news items (same schema, source_type: news)
data/news_seen.csv       news ledger (same columns as seen.csv)
R/
  utils.R                constants (FEED_FIELDS...), UTF-8 IO, load_pipeline()
  normalize.R            clean_text, normalize_doi, title_key, make_id, authors, finalize_items
  fetch_preprints.R      bioRxiv/medRxiv details API (30 records/page, cursor paging)
  fetch_pubmed.R         E-utilities esearch (edat window) + efetch XML parsing
  fetch_news.R           Google News RSS search + plain RSS feeds; filter_news()
  pipeline.R             run_channels() (per-channel error capture), set_gh_output()
  filter_dedupe.R        keyword filter, filter_quality (types/reviews/tech), in-batch dedupe, drop_seen
  triage.R               rule tagging + triage_llm() hook (stub)
  store.R                read/append feed.yml, ledger; known_items() (both feeds + ledgers)
  validate.R             schema checks (field typos, status, tags, dates, ids)
  listing.R              approved items -> feed-listing.yml; featured_items()
  summary.R              run summary Markdown (PR body)
  newsletter.R           week's featured/new items + posts -> Markdown; Buttondown draft request; read_front_matter()
  substack.R             rendered post -> clean HTML for pasting into Substack; rich clipboard copy (macOS)
scripts/
  ingest.R               CLI: fetch -> filter -> dedupe -> triage -> append
  ingest_news.R          CLI: same flow for news -> data/news.yml
  validate_feed.R        CLI: validate data/feed.yml + data/news.yml (non-zero exit on problems)
  build_feed_listing.R   Quarto pre-render: validate; write feed-, news-, featured-listing.yml
  newsletter.R           CLI: build the weekly issue; --dry-run or create a Buttondown draft
  substack_copy.R        CLI: copy a rendered post for pasting into Substack (-> _substack_preview.html)
tests/testthat/          unit tests + synthetic fixtures (no network)
_dependencies.R          packages renv should track that no script uses via pkg::
renv.lock, renv/, .Rprofile
.github/workflows/
  ingest.yml             daily 12:17 UTC (news Saturdays only) + manual (dry_run, days, news) -> rolling PR
  deploy.yml             push to main -> quarto render -> GitHub Pages
  validate.yml           pull_request + manual: tests, validate feed, render
  newsletter.yml         Mondays 8am Pacific + manual (dry_run) -> Buttondown DRAFT
```

Generated, gitignored: `feed-listing.yml`, `news-listing.yml`, `featured-listing.yml`,
`featured-feed-listing.yml`, `featured-news-listing.yml` (must NOT
start with `_`: Quarto skips underscore files as listing contents), `_ingest_summary.md`,
`_ingest_preview.yml`, `_news_summary.md`, `_news_preview.yml`, `_newsletter_preview.md`,
`_substack_preview.html`, `_site/`.

## Run locally

```bash
Rscript -e 'renv::restore()'                       # first time / after lockfile changes
Rscript scripts/ingest.R --dry-run                 # fetch + preview, writes nothing to data/
Rscript scripts/ingest.R                           # append new items to data/feed.yml
Rscript scripts/ingest.R --days=3 --source=pubmed  # options: --source=all|preprints|pubmed,
                                                   #   --data-dir=DIR, --config=FILE
Rscript scripts/ingest_news.R --dry-run            # news: preview only (-> _news_preview.yml)
Rscript scripts/ingest_news.R                      # append new news to data/news.yml (--days, --data-dir, --config)
Rscript scripts/validate_feed.R                    # check data/feed.yml + data/news.yml
Rscript -e 'testthat::test_dir("tests/testthat")'  # unit tests (offline)
quarto preview                                     # live preview (runs pre-render)
quarto render                                      # full build into _site/
CFBLOG_FEED=path/to/other.yml quarto render        # render Feed from another file
CFBLOG_NEWS=path/to/news.yml quarto render         # render News from another file
Rscript scripts/newsletter.R --dry-run             # weekly issue -> _newsletter_preview.md
Rscript scripts/newsletter.R --dry-run --date=2026-12-25 --days=7   # a specific week
Rscript scripts/substack_copy.R posts/<slug>       # copy a rendered post for Substack (--no-copy, --offline)
```

Optional env: `ENTREZ_KEY` (NCBI API key; raises the E-utilities rate limit).
`BUTTONDOWN_API_KEY` creates the newsletter draft (never needed for --dry-run).
A full ingest takes ~2 minutes, mostly bioRxiv API latency.

New post: create `posts/YYYY-MM-DD-slug/index.qmd` with `title`, `description`,
`date`, `categories`. Posts are frozen (`freeze: true`); outputs go in
`_freeze/`, which is committed. Curated roundups get the `roundup` category
(own feed, `blog-roundup.xml`); write each paper's takeaway as a fenced div,
`::: takeaway` / `**Clove:** text` / `:::` (same box and rabbit icon as
featured items: `.takeaway > p:first-child > strong:first-child` in styles.scss).

## Feed item schema (data/feed.yml)

```yaml
- id: "doi:10.64898/2026.12.16.26370708"   # doi:<doi> | pmid:<pmid> | title:<hash12>
  doi: "10.64898/2026.12.16.26370708"      # lowercase, no prefix; ~ if none
  pmid: ~
  title: "..."
  authors: "Last FI, Last FI, et al."      # first max_authors names
  source: "medRxiv"                        # server or journal (ISO abbreviation)
  source_type: "preprint"                  # preprint | journal | news
  via: "medrxiv:oncology"                  # channel that found it ("pubmed", "<server>:<category>")
  url: "https://..."                       # preprint page, else doi.org, else PubMed
  published_date: "2026-12-18"             # preprint post date / PubMed epub date (fallback: entry date)
  ingested_date: "2026-12-19"
  abstract: "..."
  tags:                                    # >= 1, from config vocabulary
    - cancer/MRD
  status: pending                          # pending | approved | rejected
  note: ~                                  # owner's optional one-liner
  featured: ~                              # owner: "YYYY-MM-DD" (date featured) to feature it
  takeaway: ~                              # owner: one-liner; "Takeaway:" box on home featured items
```

## Pipeline behavior

- Window: last `lookback_days` by PubMed entry date / preprint post date
  (papers 7, run daily; news 9, run weekly);
  overlap with earlier runs is expected and removed by the ledger.
- Preprints: only version 1 by default (`first_version_only`).
- Keyword regexes (title + abstract) apply to every source.
- Quality filter for papers (`quality:` in config/ingest.yml,
  `filter_quality()`, after keywords): drops PubMed publication types
  (errata, retractions, case reports, news) and correction/case-report
  titles; reviews/editorials (by type or review wording in the title, since
  new records lack the Review type) unless the journal is on
  `reviews: journals:`; biosensor/nanomaterial/chemistry journals and titles
  and veterinary work (`exclude:`); and peripheral mentions (no keyword in
  the title and < `min_abstract_mentions` (2) keyword matches in the
  abstract). Needs the transient `pub_types` column from `fetch_pubmed()`
  (dropped by `finalize_items()`); preprints have none.
- Dedupe: within a batch by DOI then normalized title (PubMed rows first, so
  journal versions beat preprints); against both feeds and both ledgers
  (`known_items()`: feed.yml, news.yml, seen.csv, news_seen.csv) by id, DOI,
  or title key, so a paper isn't re-added as news or vice versa. A preprint seen earlier blocks its later journal version if the
  title is unchanged.
- One failing channel doesn't stop the others (reported in the summary); the
  script exits 1 only if every channel fails.
- Writes `new_items=N` to `$GITHUB_OUTPUT` when set (the ingest workflow reads it).
- Tag rules: every matching rule adds its tag; `field: title` limits a rule to
  the title. LLM hook: implement `triage_llm()` in `R/triage.R` (contract in
  comments) and set `triage: method: llm`.
- **News** (`scripts/ingest_news.R`, `config/news.yml`): channels
  `googlenews:<label>` (Google News RSS search, `q ... when:<days>d`) and
  `rss:<label>` (plain RSS). Items keep the paper schema with
  `source_type: news`, `via` = channel, `source` = publisher (Google's
  `<source>`; the " - Publisher" title suffix is stripped), `abstract` = RSS
  description (Google gives none), `doi`/`pmid` = `~`, id `title:<hash12>`.
  RSS feeds are always keyword-filtered (shared regexes from
  `config/ingest.yml`); Google results only if `keyword_filter: true` (the
  queries are already specific). Google results must also come from an
  allowed publisher (`google_news: allowed:` = exact `sources` names, or
  `patterns` regexes for universities, cancer centers, agencies, societies;
  case-insensitive; `source_allowed()`). RSS feeds skip the allowlist.
  `exclude_sources` drops publishers by name for every channel.
  Same dedupe + tag rules; own ledger `data/news_seen.csv`. Writes
  `new_news=N` to `$GITHUB_OUTPUT`. Expect ~5 items/day; several outlets may
  cover the same story (owner rejects extras).

## Decisions

- **Preprints via API, not RSS.** The `connect.*rxiv.org/*_xml/<subject>` URLs
  404; the working `*_xml.php?subject=` feeds cap at ~30 items, which loses
  items in busy subjects (bioinformatics had 43 on one day). Use
  `api.biorxiv.org/details/{server}/<from>/<to>/<cursor>?category=<subject>`.
- **Data format: YAML**, append-only by the bot so manual edits and comments
  survive; separate ledger so deleted items never come back.
- **Tags:** multiple per item, from a fixed vocabulary in `config/ingest.yml`.
- **Feed page:** pre-render converts approved items to `feed-listing.yml`;
  a Quarto listing with a custom EJS template gives tag filtering (sidebar),
  text filtering over title/source/authors/note/abstract, and pagination.
  Links use the item's own `url` field (Quarto's `path` triggers file lookups).
  Custom templates get `items` and `metadataAttrs()`, not `listing`.
  Tag chips must call `quartoListingCategory('<%= utils.b64encode(category) %>')`
  (Quarto 1.11 base64-decodes the argument; plain text throws). Verified on
  1.11.9 (Quarto < 1.4 doesn't decode, so chips wouldn't filter there).
- **Layout:** every page is one centered column. `_quarto.yml` sets
  `page-layout: custom` for all pages (no Quarto grid; don't set
  `page-layout: full` on a page). In `styles.scss`, the navbar contents,
  `#quarto-content`, and the post title banner's inner `.quarto-title` /
  `.quarto-title-meta` and the footer share `$page-column-width` + `$page-gutter` (banner
  background stays full width). Custom layout has no margin column, so Quarto
  drops its category sidebar: `feed-listing.ejs` and `post-listing.ejs` draw a
  `.quarto-listing-category.listing-tag-bar` row from `items` (counts computed
  in the template; `data-category` = `utils.b64encode(tag)`, All = `""`), which
  quarto-listing.js wires up on load. Keep `categories: true` on those listings.
  No margin content (`.column-margin`, margin TOC) in this layout.
- **About page:** `body.page-about #title-block-header` is visually hidden
  (Bootstrap `visually-hidden`: the "About" h1 stays for screen readers and
  search), so the page opens with its own `##` heading. Body text can use
  `![](images/X.png){.inline-icon alt=""}` (takeaway-sized inline icon) and
  `[Text](url){.subscribe-link}` (inline button; shares the
  `button-link` mixin with the navbar Subscribe button).
- **Navbar:** all items under `navbar: right`; the last one, "Subscribe",
  links straight to the Substack subscribe page
  (`https://clovefromhaystack.substack.com/subscribe`; `_quarto.yml` can't
  use `{{< meta >}}` there, so keep it in sync with `newsletter: substack:`)
  and is styled as a button in `styles.scss` by matching
  `.nav-link[href*="substack.com/subscribe"]` (Quarto nav items can't take a
  class; its `li` is flex-centered on desktop via `:has()`).
- **Icon slots:** `$icon-size` (40px) images hanging in the left margin (absolutely
  positioned `::before`, `$icon-gap` left of the element). When the margin
  beside the column is too narrow, the element gets `margin-left` equal to
  exactly the missing room (pure CSS from `100vw`, `$icon-margin`), so text
  shifts only when necessary and on phones the icon lines up with the text
  edge; home featured cards use `$narrow: hide` (icon size clamps to 0 as soon
  as room is missing). Set in `styles.scss` defaults: each
  `$icon-*` is `null` (dashed placeholder) or `url("images/...")` (Quarto
  copies the file next to the CSS). Slots: home section headings (Featured,
  Recent articles, Latest news, Newsletter), home latest-post card, each home
  featured card, page titles via `$icon-page-titles` keyed by the page's
  `body-classes: page-<name>` (blog, feed, news, featured, newsletter; about
  has no entry because its title block is visually hidden),
  and post titles (`.quarto-title-banner h1.title`). Featured cards use
  `$icon-size-featured-item` (24px; same gap). New page: add
  `body-classes: page-<name>` and a map entry. Mixin
  `icon-slot($image, $top, $size, $narrow: shift | hide)`.
- **Footer:** `website: page-footer` in `_quarto.yml`: `mailto:` link to
  clove@haystack.blog (left), icon credit as a plain string (`center:`;
  Quarto has no `middle`), blog RSS icon (right). Quarto drops an item's
  icon when it also has text; on mobile the center item stacks last. `.footer > .nav-footer` shares the column
  width; the outer items' padding is removed so they sit flush with the text.
- **Home page:** `body-classes: home`. Listings:
  latest post (`contents: posts`, `max-items: 1`), the 2 most recently
  featured papers (`featured-feed-listing.yml`, `max-items: 2`, `sort: false`;
  featured news is not on the home page), and
  the 5 newest approved items (`feed-listing.yml`, `max-items: 5`; may repeat
  featured items), then "Latest news": 5 newest approved news items
  (`news-listing.yml`). `home-feed.ejs` takes `template-params` `tag-page`
  (where tag links go; default `feed.html`, news uses `news.html`) and `empty`.
  `home-featured.ejs` takes `tag-page`, `in-page-tags` (tags call
  `quartoListingCategory` on the same page) and `empty` (`""` = no text).
- **News page:** a "Featured" section first (3 most recently featured news,
  `featured-news-listing.yml`, `home-featured.ejs`, `in-page-tags: true`), then "All news". A tag click
  filters both listings. `.news-featured:not(:has(.home-featured-item))` hides
  the section while no news is featured.
- **Featuring:** `featured: "YYYY-MM-DD"` (the date featured) on an approved
  item (paper or news). Pre-render writes all featured items (papers + news;
  Featured page) to `featured-listing.yml`, papers only to
  `featured-feed-listing.yml` (home), news only to `featured-news-listing.yml`
  (News page), each sorted
  by featured date desc (listings use `sort: false` to keep that order);
  `featured.qmd` lists them all with tag filter + search. Validation requires
  featured items to be approved and rejects `note: feature` (notes are public).
  The bot writes `featured: ~` on new items; existing items were given the same
  empty slot (2026-12-20). Optional `takeaway` renders as an outlined
  `.takeaway` box (label "Clove:", preceded by the `$icon-takeaway` image,
  Rabbit.png at 1.5em, via `.takeaway-label::before`) on the home page's featured items
  and on the Featured page. The shared `feed-listing.ejs` shows it only when
  the listing sets `template-params: show-takeaway: true` (featured.qmd does;
  feed.qmd doesn't). Templates read that as `templateParams`.
  Home tag links go to `feed.html#category=<encodeURIComponent(tag)>`, which
  the Feed page applies on load. Don't put classes on `##` headings inside
  these divs: Pandoc moves them onto the enclosing section.
- **Fonts:** headings + navbar use `$condensed-font-family` (styles.scss):
  an `@font-face` "Haystack Condensed" mapped via `local()` to the installed
  Helvetica Neue Condensed Bold (macOS/iOS; bold only, nothing downloaded),
  then Archivo Narrow (Google Fonts, in `_includes/google-fonts.html`), then
  Arial Narrow. Archivo Narrow is width-matched (within ~2%).
- **Hero:** `index.qmd` uses an `<img class="home-hero-image">` of
  `images/SVG/hero.svg` (not a CSS background), capped at 400px tall. The SVG
  sets its text in HelveticaNeue-CondensedBold; inside `<img>` it can only use
  installed fonts, so outline the text when exporting for non-Apple devices.
  No navbar logo.
- **Assets:** post images live in the post folder; site-wide images in
  `images/`. `url()` paths in `styles.scss` are resolved from the project root
  and Quarto copies those files next to the compiled CSS
  (`site_libs/bootstrap/images/...`), so no `resources:` entry is needed.
- **Newsletter (Substack for readers, Buttondown for the draft)**
  (2026-12-24): readers subscribe on Substack
  (`newsletter: substack:` in `_quarto.yml` = the publication URL, read via
  `{{< meta >}}`). Signup boxes are Substack's official embed, an iframe of
  `<url>/embed` (`.subscribe-embed`: 480px max, 320px tall, 390px on phones
  because it doesn't resize itself; owner approved the third-party embed).
  Substack's form posts to an undocumented `/api/v1/free?nojs=true`; a
  hand-made form posting there was not used (a test post got 403). The
  Every blog post ends with the same embed (`.post-subscribe`, set off by a
  top border): `_filters/post-subscribe.lua`, a Lua filter enabled in
  `posts/_metadata.yml`, reads the URL from the merged project metadata and
  appends it as the last block; `subscribe: false` in a post's front matter
  skips it. `scripts/substack_copy.R` strips it (and any iframe) from the
  Substack copy. The
  navbar button, About page link and Past issues go to `<url>/subscribe` and
  `<url>/archive`. Buttondown's "check your inbox" redirect bar was removed;
  `$accent` (#4f5895, muted indigo, white text passes AA) stays in the palette.
  The Monday draft is still built in Buttondown (owner's choice, as copy for
  the issue): `scripts/newsletter.R` builds the issue from the last `days` (window is
  the `days` days ending on the run date, start day excluded, so weekly
  issues never overlap; Monday runs cover Tuesday-Monday): items featured in the window (with takeaways), posts dated in
  it, other approved papers ingested in it, and an "In the news" list of
  approved news ingested in it (`max_news_items`); then POSTs to
  `https://api.buttondown.com/v1/emails` with `Authorization: Token`,
  `X-API-Version`, and **`status: "draft"` always** (the API default
  `about_to_send` emails everyone immediately; a test guards this). Empty week
  -> no draft. Body must not start with `---` (Buttondown rejects front matter).
- **SEO / link previews** (2026-12-24): `website:` sets `open-graph: true`,
  `twitter-card: true`, `image: images/share.png` (+ `image-alt`). share.png
  was rendered from hero.svg with macOS Quick Look (`qlmanage -t`, which uses
  the installed condensed font), cropped and padded with `sips` to 1200x630;
  re-export it if the hero changes. Each page sets `pagetitle` (tab + search
  title; the visible H1 stays) and, where it has no visible `description`,
  `description-meta: &desc "..."` plus `open-graph: description: *desc` and
  `twitter-card: description: *desc` (Quarto doesn't copy description-meta
  into the preview tags). Keep descriptions under ~155 characters. AI
  crawlers are not blocked (Quarto's robots.txt only lists the sitemap).
  `llms.txt` (root, `project: resources`) summarizes the site; update its
  page list when pages change.
- **Substack cross-posting** (2026-12-24): Substack has no official
  publishing API (unofficial clients need the login cookie; not used), so
  roundups are copied by hand. `scripts/substack_copy.R posts/<slug>` reads
  the rendered `_site/posts/<slug>/index.html`, keeps `#quarto-content` minus
  the title block, scripts, anchors and the subscribe bar, turns takeaway
  divs into `<blockquote>`, makes links/images absolute on the live site,
  strips classes, appends "Originally published on Haystack" with the post
  URL, prints title/subtitle (front matter `title`/`description`) for
  Substack's fields, writes `_substack_preview.html`, and puts HTML plus a
  plain-text fallback on the macOS clipboard (osascript JXA, NSPasteboard;
  `<meta charset="utf-8">` keeps curly quotes intact). It warns if the post
  isn't live yet (Substack fetches pasted images by URL), wasn't re-rendered
  after edits, or isn't tagged `roundup`. Owner decision pending: whether
  roundups replace the weekly draft.
- **Search:** Quarto's built-in site search covers posts/pages (and indexes the
  Feed page as one page). Per-item pages are a possible later addition.
- **Ingest PR:** one rolling branch `ingest/auto`; runs commit on top of an open
  PR instead of resetting it, so unmerged review edits are never lost. Papers
  and news share it.
- **News sources:** Google News RSS search, because most trade sites
  (GenomeWeb, 360Dx, Precision Oncology News, Fierce, Endpoints, GlobeNewswire)
  return 403 to automated fetches and BioSpace's feed 404s; GDELT rate-limits
  (429). Google links are news.google.com redirects (they open the article in a
  browser); resolving them would need per-article fetches. STAT and Dark Daily
  RSS work directly.
- **Paper quality filter** (2026-12-24): owner asked for fewer reviews
  (unless good journals), fewer technology papers, fewer hyperspecific
  disease papers, no corrections/duplicates. On the 90 reviewed papers it
  kept 17/34 approved and 11/56 rejected; every approved drop was a
  lower-tier review (10), biosensor work (4), or a single passing mention (3:
  circRNA/miRNA papers the keywords don't cover). A stricter abstract
  threshold (3) cut nothing more that was rejected. No paper-paper
  duplicates were found; the duplicates were papers that also arrived as
  news, now blocked by `known_items()`.
- **News allowlist** (2026-12-21): from the first review (16 approved of 126),
  approved items came from major outlets, oncology/diagnostics trade press,
  and cancer centers/universities; unfiltered Google results were ~70%
  aggregators, markets sites, press-release wires, local news and
  self-published posts. The allowlist kept 11/16 approved and dropped 84/110
  rejected; a live run went from 156 to 36 items/week. Low-authority sites
  the owner approved once (Medical Daily, Oncodaily, scanx.trade, Indian
  Pharma Post) were left off deliberately. A headline keyword filter was
  tested and rejected: it dropped 8/11 approved headlines.

## CI (GitHub Actions)

- All jobs: `ubuntu-24.04`, R from `renv.lock` (`setup-r` with `r-version: renv`,
  Posit binaries), packages via `setup-renv` (cached on the lockfile hash),
  `LANG=C.UTF-8`.
- Quarto is pinned by `QUARTO_VERSION` in `deploy.yml` and `validate.yml`
  (keep the two in sync; bump deliberately).
- **Schedules:** ingest daily 12:17 UTC for papers; news only when that run
  falls on a Saturday (UTC; `newsday` step; manual runs use the `news` input,
  default true). New items stay `pending` until reviewed in the rolling PR
  (2026-12-23: kept that way while the paper feed is tuned). Newsletter draft
  Mondays 8am Pacific. Cron is UTC with no
  DST, so newsletter.yml schedules 15:00 and 16:00 UTC Mondays and its `when`
  job passes only the slot matching `TZ=America/Los_Angeles date +%Z`
  (15:00 = PDT, 16:00 = PST; checked via `github.event.schedule`, so a
  delayed run still counts). A missed Saturday news run: run the workflow
  by hand (the 9-day news lookback covers a short delay; `days` for longer).
- **ingest.yml:** if an open PR from `ingest/auto` exists, check out that branch
  and merge `main` into it (a conflict fails the run with an error pointing at
  the PR); otherwise reset `ingest/auto` to `main`. Run `scripts/ingest.R`,
  then (news days only) `scripts/ingest_news.R` (`continue-on-error`: it runs
  even if papers failed, and its failure never blocks papers). Both summaries are combined
  into `_run_summary.md`. If `new_items > 0` or `new_news > 0`, commit
  `data/feed.yml`, `data/seen.csv`, `data/news.yml`, `data/news_seen.csv` and
  either push (open PR; summary posted as a PR comment) or force-push with
  lease and `gh pr create` (summary as PR body). 0 new items -> no commit. Dry
  run uploads both summaries + previews as an artifact. Every run adds the
  summary to the job page. Actions expressions have no `+`: compare each count
  with `> 0`. Closing the PR unmerged discards its items (they may
  return while inside the lookback window).
- Bot PRs (opened with `GITHUB_TOKEN`) don't trigger other workflows, so
  `validate.yml` doesn't run on them automatically; the owner's pushes to the
  PR do trigger it, and it can be run by hand. The ingest script validates new
  items itself, and deploy's pre-render validates the whole feed, so an invalid
  `feed.yml` never deploys.
- The branch/PR shell steps were tested locally against a bare git remote with
  a stubbed `gh` (new PR, append to open PR with review edits + main changes,
  0 items, merge conflict, closed PR with stale branch).

### One-time GitHub setup

1. Create the repo, push `main`.
2. Settings > Pages > Source: **GitHub Actions**.
3. Settings > Actions > General > Workflow permissions: **Read and write**, and
   tick **Allow GitHub Actions to create and approve pull requests**.
4. Settings > General: tick **Automatically delete head branches**.
5. Optional: secret `ENTREZ_KEY` (NCBI API key).
6. Optional: protect `main` (require PRs; require the Validate check).
7. Newsletter: secret `BUTTONDOWN_API_KEY` (from buttondown.com/keys).

## Open TODOs (owner)

- Set `author` in `posts/_metadata.yml`.
- Register haystack.blog in Google Search Console and Bing Webmaster Tools
  (a DNS TXT record at GoDaddy verifies the whole domain; Bing can import
  from Search Console) and submit https://haystack.blog/sitemap.xml.
- About page: consider adding how items are chosen.
- Newsletter: readers are on Substack (clovefromhaystack.substack.com); the
  Buttondown draft (user `haystack`) needs the `BUTTONDOWN_API_KEY` secret.
  Existing Buttondown subscribers can be imported into Substack.
- Quarto 1.11.9 is installed locally (on PATH) and pinned in CI; upgrade both together.
- R is pinned to 4.3.1 in `renv.lock` (CI uses it). To move to a newer R,
  upgrade locally, then `renv::snapshot()`.
- Tune keyword/tag regexes and `quality:` lists in `config/ingest.yml` after reviewing real runs.
