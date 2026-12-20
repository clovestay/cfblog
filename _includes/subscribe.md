<!-- Newsletter signup (Buttondown). Included on the home, Featured and
     Newsletter pages. The username comes from `newsletter: buttondown:` in
     _quarto.yml. Buttondown requires a plain form post (no fetch/JS). -->

::: {.subscribe}
```{=html}
<form class="subscribe-form" action="https://buttondown.com/api/emails/embed-subscribe/{{< meta newsletter.buttondown >}}" method="post">
<label class="subscribe-label" for="subscribe-email">Get the week's featured papers by email</label>
<div class="subscribe-row">
<input class="subscribe-input" type="email" id="subscribe-email" name="email" placeholder="you@example.com" autocomplete="email" required>
<input type="hidden" name="embed" value="1">
<button class="subscribe-button" type="submit">Subscribe</button>
</div>
<p class="subscribe-fineprint">Weekly, free, unsubscribe anytime.</p>
</form>
```
:::
