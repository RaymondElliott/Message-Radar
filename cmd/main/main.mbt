///|
/// Information radar CLI.
///
/// Live mode (batch fetch from config):
///   moon run cmd/main -- --config sources.json --state seen.json
/// Local file mode (saved feed XML, no network):
///   moon run cmd/main -- examples/profinews.xml examples/hn.xml
///
/// Options:
///   --config <path>     sources/keywords/knobs JSON (live mode)
///   --state <path>      seen-links JSON, read + written back
///   --out <path>        also write the brief to this file
///   --top <n>           override Top N
///   --threshold <n>     override score threshold
///   --max-age <days>    override expiry window
///   --proxy <url>       override proxy (default: config, else
///                       HTTPS_PROXY / https_proxy env, else direct)
///   --no-state-write    read state but do not update it (dry run)
///
/// One failing source never aborts the run; its status row in
/// the brief says why. Exit code stays 0 unless usage is wrong.

///|
fn arg_value(argv : Array[String], flag : String) -> String {
  for i in 1..<(argv.length() - 1) {
    if argv[i] == flag {
      return argv[i + 1]
    }
  }
  ""
}

///|
fn has_flag(argv : Array[String], flag : String) -> Bool {
  for a in argv {
    if a == flag {
      return true
    }
  }
  false
}

///|
fn parse_int_or(s : String, fallback : Int32) -> Int32 {
  let mut n = 0
  let mut any = false
  let mut neg = false
  for c in s {
    if c == '-' && !any {
      neg = true
    } else if c >= '0' && c <= '9' {
      n = n * 10 + (c.to_int() - '0'.to_int())
      any = true
    } else {
      return fallback
    }
  }
  if any {
    if neg { -n } else { n }
  } else {
    fallback
  }
}

///|
async fn read_file_or(path : String, fallback : String) -> String {
  if path == "" {
    return fallback
  }
  let r = Ok(@fs.read_text(path)) catch { e => Err(e) }
  match r {
    Ok(text) => text
    Err(_) => fallback
  }
}

///|
async fn main {
  let argv = @env.args()
  let config_path = arg_value(argv, "--config")
  let state_path = arg_value(argv, "--state")
  let out_path = arg_value(argv, "--out")
  let now_sec = (@env.now() / 1000).to_int64()

  let mut cfg = @radar.default_config()
  if config_path != "" {
    cfg = @radar.parse_config(read_file_or(config_path, "{}"))
  }
  let top_n = parse_int_or(arg_value(argv, "--top"), cfg.top_n)
  let threshold = parse_int_or(arg_value(argv, "--threshold"), cfg.threshold)
  let max_age = parse_int_or(arg_value(argv, "--max-age"), cfg.max_age_days)
  let mut proxy = arg_value(argv, "--proxy")
  if proxy == "" {
    proxy = cfg.proxy
  }
  if proxy == "" {
    proxy = @env.get_env_var("HTTPS_PROXY").unwrap_or(
      @env.get_env_var("https_proxy").unwrap_or(""),
    )
  }

  let statuses : Array[@radar.ChannelStatus] = []
  let all : Array[@radar.Item] = []

  if config_path != "" {
    // live batch fetch; single-source failure is a status row
    for source in cfg.sources {
      let r = Ok(@radar.fetch_feed(source, proxy)) catch { e => Err(e) }
      match r {
        Ok(items) => {
          statuses.push({
            source: source.name,
            ok: true,
            count: items.length(),
            note: source.url,
          })
          for it in items {
            all.push(it)
          }
        }
        Err(e) =>
          statuses.push({
            source: source.name,
            ok: false,
            count: 0,
            note: "\{e}",
          })
      }
    }
  } else {
    // local feed files: positional args not starting with --
    let mut prev_was_flag = false
    for i in 1..<argv.length() {
      let a = argv[i]
      if prev_was_flag {
        prev_was_flag = false
        continue
      }
      if a.has_prefix("--") {
        prev_was_flag = a != "--no-state-write"
        continue
      }
      let text = read_file_or(a, "")
      if text == "" {
        statuses.push({ source: a, ok: false, count: 0, note: "unreadable" })
        continue
      }
      let items = @radar.parse_feed(text, { name: a, url: a, weight: 2, })
      statuses.push({
        source: a,
        ok: true,
        count: items.length(),
        note: "local file",
      })
      for it in items {
        all.push(it)
      }
    }
  }

  // cross-run dedup state
  let seen = if state_path != "" {
    @radar.seen_from_json(read_file_or(state_path, "[]"))
  } else {
    []
  }
  let (fresh, seen_skipped) = @radar.filter_new(all, seen)
  let (kept, dropped) = @radar.dedup(fresh)
  let top = @radar.top_n(kept, cfg.keywords, top_n, threshold, now_sec, max_age)
  let brief = @radar.render_brief(
    @radar.format_date(now_sec),
    statuses,
    top,
    dropped,
    seen_skipped,
  )
  println(brief)
  if out_path != "" {
    @fs.write_text(out_path, brief)
  }
  if state_path != "" && !has_flag(argv, "--no-state-write") {
    @fs.write_text(
      state_path,
      @radar.seen_to_json(@radar.merge_seen(seen, all)),
    )
  }
}
