-- Append the Substack signup embed to the end of every blog post (enabled in
-- posts/_metadata.yml). The URL comes from `newsletter: substack:` in
-- _quarto.yml; the markup matches _includes/subscribe.md. A post can opt out
-- with `subscribe: false` in its front matter.
function Pandoc(doc)
  if not quarto.doc.is_format("html") then return doc end
  if doc.meta.subscribe == false then return doc end
  local newsletter = doc.meta.newsletter
  local url = newsletter and newsletter.substack and pandoc.utils.stringify(newsletter.substack)
  if not url or url == "" then return doc end

  local iframe = string.format(
    '<iframe class="subscribe-embed" src="%s/embed" title="Subscribe to the Haystack newsletter on Substack" loading="lazy" scrolling="no"></iframe>',
    url
  )
  doc.blocks:insert(pandoc.Div({ pandoc.RawBlock("html", iframe) }, pandoc.Attr("", { "subscribe", "post-subscribe" })))
  return doc
end
