# cfblog

A Quarto blog and curated news feed on cell-free DNA and RNA diagnostics.

```bash
Rscript -e 'renv::restore()'
quarto preview
```

A daily GitHub Actions job fetches new bioRxiv/medRxiv/PubMed items into one
rolling pull request for review; merging to `main` deploys the site to GitHub
Pages. See `CLAUDE.md` for layout, conventions, CI, and one-time repo setup.
