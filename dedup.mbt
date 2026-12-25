///|
/// Normalize a URL for dedup: lowercase, drop fragment, drop tracking
/// query params (utm_*, ref, fbclid, gclid), drop trailing slash.
pub fn normalize_url(url : String) -> String {
  let mut s = url.trim().to_owned().to_lower()
  // drop fragment
  match s.split_once("#") {
    Some((head, _)) => s = head.to_owned()
    None => ()
  }
  // split query
  let (base, query) = match s.split_once("?") {
    Some((b, q)) => (b.to_owned(), q.to_owned())
    None => (s, "")
  }
  let kept : Array[String] = []
  if query != "" {
    for part in query.split("&") {
      let p = part.to_owned()
      let key = match p.split_once("=") {
        Some((k, _)) => k.to_owned()
        None => p
      }
      if key.has_prefix("utm_") ||
        key == "ref" ||
        key == "fbclid" ||
        key == "gclid" {
        continue
      }
      kept.push(p)
    }
  }
  let mut out = base
  if out.has_suffix("/") && out.length() > 8 {
    out = out[:out.length() - 1].to_owned()
  }
  if kept.length() > 0 {
    out = out + "?" + kept.join("&")
  }
  out
}

///|
/// Dedup items by normalized link, keeping first occurrence.
/// Returns (kept, dropped_count).
pub fn dedup(items : Array[Item]) -> (Array[Item], Int32) {
  let seen : Map[String, Bool] = Map([])
  let kept : Array[Item] = []
  let mut dropped = 0
  for item in items {
    let key = normalize_url(item.link)
    if seen.contains(key) {
      dropped += 1
    } else {
      seen[key] = true
      kept.push(item)
    }
  }
  (kept, dropped)
}

///|
test "normalize strips tracking and fragment" {
  assert_eq(
    normalize_url("HTTPS://Example.com/Post/?utm_source=x&id=3#frag"),
    "https://example.com/post?id=3",
  )
}

///|
test "normalize keeps clean url" {
  assert_eq(
    normalize_url("https://example.com/feed"),
    "https://example.com/feed",
  )
}

///|
test "dedup drops same normalized link" {
  let items = [
    {
      title: "a",
      link: "https://x.com/1?utm_a=1",
      summary: "",
      source: "s",
      weight: 1,
    published: 0,
    },
    {
      title: "a2",
      link: "https://x.com/1",
      summary: "",
      source: "s",
      weight: 1,
    published: 0,
    },
    {
      title: "b",
      link: "https://x.com/2",
      summary: "",
      source: "s",
      weight: 1,
    published: 0,
    },
  ]
  let (kept, dropped) = dedup(items)
  assert_eq(kept.length(), 2)
  assert_eq(dropped, 1)
}
