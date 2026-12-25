///|
/// Keyword profile: (keyword, points). Title hits count double.
pub fn default_keywords() -> Array[(String, Int32)] {
  [
    ("profinet", 10),
    ("ethercat", 10),
    ("canopen", 9),
    ("ethernet/ip", 9),
    ("functional safety", 8),
    ("tsn", 7),
    ("foc", 7),
    ("embodied", 7),
    ("agent", 6),
    ("moonbit", 8),
    ("hackathon", 8),
    ("bounty", 8),
    ("embedded", 6),
    ("rtos", 6),
    ("robot", 5),
    ("ai", 3),
  ]
}

///|
fn clamp20(x : Int32) -> Int32 {
  if x < 0 {
    0
  } else if x > 20 {
    20
  } else {
    x
  }
}

///|
/// Five-dimension score.
/// relevance: keyword hits (title x2). authority: source weight.
/// novelty: summary length signal. actionability: actionable verbs.
/// timeliness: caller passes age_days (0 = today).
pub fn score_item(
  item : Item,
  keywords : Array[(String, Int32)],
  age_days : Int32,
) -> Score {
  let title = item.title.to_lower()
  let body = (item.title + " " + item.summary).to_lower()
  let mut rel = 0
  for (kw, pts) in keywords {
    if title.contains(kw) {
      rel += pts * 2
    } else if body.contains(kw) {
      rel += pts
    }
  }
  let authority = clamp20(item.weight * 6)
  let novelty = clamp20(item.summary.length() / 40)
  let mut act = 0
  for
    verb in [
      "release", "announce", "open", "deadline", "apply", "download", "guide", "tutorial",
    ] {
    if body.contains(verb) {
      act += 4
    }
  }
  let timeliness = if age_days <= 1 {
    20
  } else if age_days <= 7 {
    14
  } else if age_days <= 30 {
    8
  } else if age_days <= 120 {
    3
  } else {
    0
  }
  {
    relevance: clamp20(rel),
    authority,
    novelty,
    actionability: clamp20(act),
    timeliness,
  }
}

///|
/// Score, drop expired (known age > max_age_days), sort by total
/// desc then newest first, keep Top N above threshold.
/// Unknown publish date: kept, timeliness scored as 30 days old.
/// Empty result = silence: nothing worth pushing.
pub fn top_n(
  items : Array[Item],
  keywords : Array[(String, Int32)],
  n : Int32,
  threshold : Int32,
  now_sec : Int64,
  max_age_days : Int32,
) -> Array[Scored] {
  let scored : Array[Scored] = []
  for item in items {
    let age = age_days(now_sec, item.published)
    if age > max_age_days {
      continue
    }
    let score = score_item(item, keywords, if age < 0 { 30 } else { age })
    if score.total() >= threshold {
      scored.push({ item, score, })
    }
  }
  // insertion sort desc (small N by design)
  for i in 1..<scored.length() {
    let mut j = i
    while j > 0 &&
      (scored[j].score.total() > scored[j - 1].score.total() ||
        (scored[j].score.total() == scored[j - 1].score.total() &&
          scored[j].item.published > scored[j - 1].item.published)) {
      let tmp = scored[j]
      scored[j] = scored[j - 1]
      scored[j - 1] = tmp
      j -= 1
    }
  }
  if scored.length() > n {
    scored[:n].to_owned()
  } else {
    scored
  }
}

///|
test "score relevant title high" {
  let item = {
    title: "PROFINET over SPE announced",
    link: "https://x.com/1",
    summary: "release guide",
    source: "PI",
    weight: 3,
  published: 0,
  }
  let s = score_item(item, default_keywords(), 0)
  assert_true(s.relevance >= 20)
  assert_eq(s.authority, 18)
  assert_true(s.total() >= 50)
}

///|
test "score irrelevant low and silence" {
  let items = [
    {
      title: "Celebrity gossip roundup",
      link: "https://x.com/9",
      summary: "fun",
      source: "tabloid",
      weight: 1,
    published: 0,
    },
  ]
  let top = top_n(items, default_keywords(), 5, 40, 0, 120)
  assert_eq(top.length(), 0)
}

///|
test "top_n sorts and caps" {
  let items = [
    {
      title: "robot news",
      link: "https://x.com/a",
      summary: "",
      source: "s",
      weight: 1,
    published: 0,
    },
    {
      title: "EtherCAT release",
      link: "https://x.com/b",
      summary: "guide",
      source: "s",
      weight: 3,
    published: 0,
    },
    {
      title: "agent hackathon open",
      link: "https://x.com/c",
      summary: "",
      source: "s",
      weight: 2,
    published: 0,
    },
  ]
  let top = top_n(items, default_keywords(), 2, 20, 0, 120)
  assert_eq(top.length(), 2)
  assert_true(top[0].score.total() >= top[1].score.total())
}

///|
test "top_n drops expired keeps unknown date" {
  let now = parse_iso8601("2026-12-25T12:00:00Z")
  let mk = fn(title : String, published : Int64) -> Item {
    { title, link: "https://x.com/" + title, summary: "release guide", source: "s", weight: 3, published, }
  }
  let items = [
    mk("EtherCAT old", parse_iso8601("2026-01-01T00:00:00Z")),
    mk("EtherCAT fresh", parse_iso8601("2026-12-25T00:00:00Z")),
    mk("EtherCAT nodate", 0),
  ]
  let top = top_n(items, default_keywords(), 5, 20, now, 120)
  assert_eq(top.length(), 2)
  assert_eq(top[0].item.title, "EtherCAT fresh")
}
