///|
fn strip_cdata(s : String) -> String {
  let t = s.trim().to_owned()
  if t.has_prefix("<![CDATA[") && t.has_suffix("]]>") {
    t[9:t.length() - 3].to_owned()
  } else {
    t
  }
}

///|
fn decode_entities(s : String) -> String {
  s
  .replace_all(old="&amp;", new="&")
  .replace_all(old="&lt;", new="<")
  .replace_all(old="&gt;", new=">")
  .replace_all(old="&quot;", new="\"")
  .replace_all(old="&#39;", new="'")
  .replace_all(old="&apos;", new="'")
}


///|
/// Strip HTML tags from a summary, collapse whitespace runs.
pub fn strip_html(s : String) -> String {
  let mut out = ""
  let mut in_tag = false
  let mut last_space = true
  for c in s {
    if c == '<' {
      in_tag = true
    } else if c == '>' {
      in_tag = false
      if !last_space {
        out += " "
        last_space = true
      }
    } else if !in_tag {
      if c == ' ' || c == '\n' || c == '\t' || c == '\r' {
        if !last_space {
          out += " "
          last_space = true
        }
      } else {
        out += "\{c}"
        last_space = false
      }
    }
  }
  out.trim().to_owned()
}

///|
/// Extract inner text of first <tag>...</tag> in block, "" if absent.
fn tag_text(block : String, tag : String) -> String {
  let open = "<" + tag + ">"
  let close = "</" + tag + ">"
  match block.split_once(open) {
    Some((_, rest)) =>
      match rest.to_owned().split_once(close) {
        Some((inner, _)) => decode_entities(strip_cdata(inner.to_owned()))
        None => ""
      }
    None => ""
  }
}

///|
/// Atom link: <link href="..."/> first occurrence.
fn atom_link(block : String) -> String {
  match block.split_once("href=\"") {
    Some((_, rest)) =>
      match rest.to_owned().split_once("\"") {
        Some((url, _)) => decode_entities(url.to_owned())
        None => ""
      }
    None => ""
  }
}


///|
fn first_nonempty(a : String, b : String) -> String {
  if a != "" { a } else { b }
}

///|
/// Split feed XML into item/entry blocks.
fn blocks(xml : String, tag : String) -> Array[String] {
  let out : Array[String] = []
  let open = "<" + tag
  let close = "</" + tag + ">"
  let mut rest = xml
  while true {
    match rest.split_once(open) {
      Some((_, tail)) => {
        let tail_s = tail.to_owned()
        match tail_s.split_once(close) {
          Some((inner, after)) => {
            out.push(inner.to_owned())
            rest = after.to_owned()
          }
          None => break
        }
      }
      None => break
    }
  }
  out
}

///|
/// Parse RSS 2.0 or Atom feed XML into items.
/// Hand-written subset parser: title/link/description|summary.
pub fn parse_feed(xml : String, source : Source) -> Array[Item] {
  let items : Array[Item] = []
  let rss_blocks = blocks(xml, "item")
  if rss_blocks.length() > 0 {
    for b in rss_blocks {
      let title = tag_text(b, "title")
      let link = tag_text(b, "link")
      if title != "" && link != "" {
        items.push({
          title,
          link,
          summary: strip_html(tag_text(b, "description")),
          published: parse_feed_date(tag_text(b, "pubDate")),
          source: source.name,
          weight: source.weight,
        })
      }
    }
    return items
  }
  for b in blocks(xml, "entry") {
    let title = tag_text(b, "title")
    let link = atom_link(b)
    if title != "" && link != "" {
      items.push({
        title,
        link,
        summary: strip_html(tag_text(b, "summary")),
        published: parse_feed_date(first_nonempty(tag_text(b, "updated"), tag_text(b, "published"))),
        source: source.name,
        weight: source.weight,
      })
    }
  }
  items
}

///|
test "parse rss items" {
  let xml = "<rss><channel><item><title>Hello &amp; World</title><link>https://x.com/1</link><description>&lt;p&gt;d1 &lt;b&gt;bold&lt;/b&gt;&lt;/p&gt;</description><pubDate>Wed, 23 Dec 2026 19:17:45 +0000</pubDate></item><item><title><![CDATA[Second]]></title><link>https://x.com/2</link></item></channel></rss>"
  let items = parse_feed(xml, { name: "s", url: "u", weight: 2, })
  assert_eq(items.length(), 2)
  assert_eq(items[0].title, "Hello & World")
  assert_eq(items[1].title, "Second")
  assert_eq(items[0].weight, 2)
  assert_eq(items[0].summary, "d1 bold")
  assert_eq(format_date(items[0].published), "2026-12-23")
}

///|
test "parse atom entries" {
  let xml = "<feed><entry><title>Rel</title><link href=\"https://x.com/r1\"/><summary>notes</summary><updated>2026-10-15T11:50:21Z</updated></entry></feed>"
  let items = parse_feed(xml, { name: "gh", url: "u", weight: 3, })
  assert_eq(items.length(), 1)
  assert_eq(items[0].link, "https://x.com/r1")
  assert_eq(format_date(items[0].published), "2026-10-15")
}

///|
test "parse empty feed" {
  let items = parse_feed("<rss><channel></channel></rss>", {
    name: "s",
    url: "u",
    weight: 1,
  })
  assert_eq(items.length(), 0)
}
