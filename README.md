# cfblog

A Quarto blog and curated news feed on cell-free DNA and RNA diagnostics.

```bash
Rscript -e 'renv::restore()'
quarto preview
```

A daily GitHub Actions job fetches new bioRxiv/medRxiv/PubMed papers (and,
on Saturdays, news) into one rolling pull request for review; merging to `main`
deploys the site to GitHub Pages. A Monday 8am Pacific job builds the
newsletter as a Buttondown draft (readers subscribe on Substack). See `CLAUDE.md` for layout, conventions, CI, and one-time repo setup.

Cross-posting a roundup to Substack (no publishing API, so it's copy and
paste): tag the post `roundup`, render and deploy it, then run
`Rscript scripts/substack_copy.R posts/<slug>` and paste into a new
Substack post.
