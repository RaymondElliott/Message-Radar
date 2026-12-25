///|
/// Split a proxy URL "http://user:pass@host:port" into the parts
/// @http.Proxy wants: ("http://host:port", user, pass).
/// Returns ("", "", "") for empty input; user/pass may be "".
pub fn split_proxy_url(raw : String) -> (String, String, String) {
  let t = raw.trim().to_owned()
  if t == "" {
    return ("", "", "")
  }
  let (scheme, rest) = match t.split_once("://") {
    Some((s, r)) => (s.to_owned(), r.to_owned())
    None => ("http", t)
  }
  let (cred, hostport) = match rest.split_once("@") {
    Some((c, h)) => (c.to_owned(), h.to_owned())
    None => ("", rest)
  }
  let (user, pass) = match cred.split_once(":") {
    Some((u, p)) => (u.to_owned(), p.to_owned())
    None => (cred, "")
  }
  (scheme + "://" + hostport, user, pass)
}

///|
/// Fetch one feed over HTTP(S). proxy_url "" means direct;
/// otherwise an HTTP proxy URL (credentials allowed). MoonBit's
/// http client does not read HTTPS_PROXY itself, so the CLI
/// passes the env value in explicitly.
pub async fn fetch_feed(source : Source, proxy_url : String) -> Array[Item] {
  let headers : Map[@http.CaseInsensitiveString, String] = Map([])
  headers["User-Agent"] = "moonbit-radar/0.2"
  let (base, user, pass) = split_proxy_url(proxy_url)
  let mut url = source.url
  let mut hops = 0
  while true {
    let (response, body) = if base == "" {
      @http.get(url, headers=headers)
    } else if user != "" {
      @http.get(url, headers=headers, proxy=@http.Proxy(base, username=user, password=pass))
    } else {
      @http.get(url, headers=headers, proxy=@http.Proxy(base))
    }
    if response.code >= 300 && response.code < 400 && hops < 3 {
      match response.headers.get("Location") {
        Some(next) => {
          url = next
          hops += 1
          continue
        }
        None => fail("feed \{source.name} redirect without Location")
      }
    }
    guard response.code is (200..<300) else {
      fail("feed \{source.name} responded \{response.code}")
    }
    return parse_feed(body.text(), source)
  }
  []
}

///|
/// Persist seen links as JSON array string (dedup state).
pub fn seen_to_json(links : Array[String]) -> String {
  let arr : Array[Json] = []
  for l in links {
    arr.push(Json::string(l))
  }
  Json::array(arr).stringify()
}

///|
pub fn seen_from_json(text : String) -> Array[String] {
  let out : Array[String] = []
  let parsed = Ok(@json.parse(text)) catch { e => Err(e) }
  match parsed {
    Ok(Json::Array(arr)) =>
      for v in arr {
        match v {
          Json::String(s) => out.push(s)
          _ => ()
        }
      }
    _ => ()
  }
  out
}

///|
/// Keep only items whose normalized link is not in seen.
/// Returns (fresh, already_seen_count).
pub fn filter_new(
  items : Array[Item],
  seen : Array[String],
) -> (Array[Item], Int32) {
  let known : Map[String, Bool] = Map([])
  for l in seen {
    known[normalize_url(l)] = true
  }
  let fresh : Array[Item] = []
  let mut skipped = 0
  for item in items {
    if known.contains(normalize_url(item.link)) {
      skipped += 1
    } else {
      fresh.push(item)
    }
  }
  (fresh, skipped)
}

///|
/// Union of old seen links and this run's items, normalized,
/// order-stable. This is what gets written back to state.
pub fn merge_seen(seen : Array[String], items : Array[Item]) -> Array[String] {
  let known : Map[String, Bool] = Map([])
  let out : Array[String] = []
  for l in seen {
    let key = normalize_url(l)
    if !known.contains(key) {
      known[key] = true
      out.push(key)
    }
  }
  for item in items {
    let key = normalize_url(item.link)
    if !known.contains(key) {
      known[key] = true
      out.push(key)
    }
  }
  out
}

///|
test "seen json roundtrip" {
  let links = ["https://x.com/1", "https://x.com/2"]
  let back = seen_from_json(seen_to_json(links))
  assert_eq(back.length(), 2)
  assert_eq(back[0], "https://x.com/1")
}

///|
test "seen json tolerates garbage" {
  assert_eq(seen_from_json("not json").length(), 0)
}

///|
test "split proxy url" {
  let (base, user, pass) = split_proxy_url("http://u:p@proxy.local:3128")
  assert_eq(base, "http://proxy.local:3128")
  assert_eq(user, "u")
  assert_eq(pass, "p")
  let (b2, u2, _) = split_proxy_url("127.0.0.1:8080")
  assert_eq(b2, "http://127.0.0.1:8080")
  assert_eq(u2, "")
  assert_eq(split_proxy_url("").0, "")
}

///|
test "filter new and merge seen" {
  let mk = fn(link : String) -> Item {
    { title: "t", link, summary: "", source: "s", weight: 1, published: 0, }
  }
  let items = [mk("https://x.com/1?utm_a=1"), mk("https://x.com/2")]
  let (fresh, skipped) = filter_new(items, ["https://x.com/1"])
  assert_eq(fresh.length(), 1)
  assert_eq(skipped, 1)
  let merged = merge_seen(["https://x.com/1"], items)
  assert_eq(merged.length(), 2)
  // second run over same items: nothing new (silence)
  let (fresh2, _) = filter_new(items, merged)
  assert_eq(fresh2.length(), 0)
}
