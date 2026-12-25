<!-- Newsletter signup: Substack's own embed (an iframe from the publication
     in `newsletter: substack:` in _quarto.yml). Included on the home,
     Featured and Newsletter pages. Styles: .subscribe-embed in styles.scss. -->

::: {.subscribe}
```{=html}
<iframe class="subscribe-embed" src="{{< meta newsletter.substack >}}/embed" title="Subscribe to the Haystack newsletter on Substack" loading="lazy" scrolling="no"></iframe>
```
:::
