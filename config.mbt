///|
/// Runtime configuration: sources, keyword weights and knobs.
/// Loaded from a JSON file so tuning never needs a recompile.
/// Every field is optional; missing or malformed values fall
/// back to defaults instead of failing the whole run.
pub(all) struct Config {
  sources : Array[Source]
  keywords : Array[(String, Int32)]
  top_n : Int32
  threshold : Int32
  max_age_days : Int32
  proxy : String // "" = direct (or HTTPS_PROXY env at CLI layer)
}

///|
pub fn default_config() -> Config {
  {
    sources: [],
    keywords: default_keywords(),
    top_n: 5,
    threshold: 35,
    max_age_days: 120,
    proxy: "",
  }
}

///|
fn json_get(obj : Map[String, Json], key : String) -> Json {
  match obj.get(key) {
    Some(v) => v
    None => Json::null()
  }
}

///|
fn json_string(v : Json, fallback : String) -> String {
  match v {
    Json::String(s) => s
    _ => fallback
  }
}

///|
fn json_int(v : Json, fallback : Int32) -> Int32 {
  match v {
    Json::Number(n, repr=_) => n.to_int()
    _ => fallback
  }
}

///|
/// Parse config JSON text. Shape:
/// {
///   "sources": [{"name": "...", "url": "...", "weight": 3}],
///   "keywords": [["profinet", 10], ["agent", 6]],
///   "top_n": 5, "threshold": 35, "max_age_days": 120,
///   "proxy": "http://user:pass@host:3128"
/// }
/// Sources without name/url are skipped; bad JSON = defaults.
pub fn parse_config(text : String) -> Config {
  let cfg = default_config()
  let parsed = Ok(@json.parse(text)) catch { e => Err(e) }
  let obj = match parsed {
    Ok(Json::Object(m)) => m
    _ => return cfg
  }
  let sources : Array[Source] = []
  match json_get(obj, "sources") {
    Json::Array(arr) =>
      for entry in arr {
        match entry {
          Json::Object(m) => {
            let name = json_string(json_get(m, "name"), "")
            let url = json_string(json_get(m, "url"), "")
            if name != "" && url != "" {
              sources.push({
                name,
                url,
                weight: json_int(json_get(m, "weight"), 1),
              })
            }
          }
          _ => ()
        }
      }
    _ => ()
  }
  let keywords : Array[(String, Int32)] = []
  match json_get(obj, "keywords") {
    Json::Array(arr) =>
      for entry in arr {
        match entry {
          Json::Array(pair) =>
            if pair.length() >= 2 {
              let kw = json_string(pair[0], "").to_lower()
              if kw != "" {
                keywords.push((kw, json_int(pair[1], 1)))
              }
            }
          _ => ()
        }
      }
    _ => ()
  }
  {
    sources,
    keywords: if keywords.length() > 0 { keywords } else { cfg.keywords },
    top_n: json_int(json_get(obj, "top_n"), cfg.top_n),
    threshold: json_int(json_get(obj, "threshold"), cfg.threshold),
    max_age_days: json_int(json_get(obj, "max_age_days"), cfg.max_age_days),
    proxy: json_string(json_get(obj, "proxy"), ""),
  }
}

///|
test "parse config full" {
  let cfg = parse_config(
    "{\"sources\":[{\"name\":\"HN\",\"url\":\"https://news.ycombinator.com/rss\",\"weight\":1},{\"name\":\"bad\"}],\"keywords\":[[\"EtherCAT\",10]],\"top_n\":3,\"threshold\":40,\"max_age_days\":30,\"proxy\":\"http://127.0.0.1:3128\"}",
  )
  assert_eq(cfg.sources.length(), 1)
  assert_eq(cfg.sources[0].name, "HN")
  assert_eq(cfg.keywords.length(), 1)
  assert_eq(cfg.keywords[0].0, "ethercat")
  assert_eq(cfg.keywords[0].1, 10)
  assert_eq(cfg.top_n, 3)
  assert_eq(cfg.threshold, 40)
  assert_eq(cfg.max_age_days, 30)
  assert_eq(cfg.proxy, "http://127.0.0.1:3128")
}

///|
test "parse config defaults on garbage" {
  let cfg = parse_config("not json")
  assert_eq(cfg.top_n, 5)
  assert_eq(cfg.max_age_days, 120)
  assert_true(cfg.keywords.length() > 0)
  let cfg2 = parse_config("{}")
  assert_eq(cfg2.sources.length(), 0)
  assert_eq(cfg2.threshold, 35)
}
