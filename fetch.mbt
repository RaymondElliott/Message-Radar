///|
/// Fetch one feed over HTTP(S). Direct connection; environments behind
/// a proxy need the proxy parameter (see README known limits).
pub async fn fetch_feed(source : Source) -> Array[Item] {
  let (response, body) = @http.get(source.url)
  guard response.code is (200..<300) else {
    fail("feed \{source.name} responded \{response.code}")
  }
  parse_feed(body.text(), source)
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
