///|
pub(all) struct ChannelStatus {
  source : String
  ok : Bool
  count : Int32
  note : String
}

///|
/// Render Markdown brief: channel status table + Top N.
/// Empty top = silence line, no filler.
pub fn render_brief(
  date : String,
  statuses : Array[ChannelStatus],
  top : Array[Scored],
  dropped : Int32,
  seen_skipped : Int32,
) -> String {
  let mut out = "# 信息雷达简报 " + date + "\n\n## 渠道状态\n\n"
  out += "| 来源 | 状态 | 条数 | 备注 |\n|---|---|---|---|\n"
  for st in statuses {
    let mark = if st.ok { "成功" } else { "失败" }
    out += "| \{st.source} | \{mark} | \{st.count} | \{st.note} |\n"
  }
  out += "\n去重丢弃：\{dropped} 条，历史已见跳过：\{seen_skipped} 条\n\n## 精选 Top \{top.length()}\n\n"
  if top.length() == 0 {
    out += "本期无高相关新增，保持沉默，不凑数。\n"
    return out
  }
  let mut i = 1
  for s in top {
    out += "\{i}. [\{s.item.title}](\{s.item.link}) — 总分 \{s.score.total()}（相关\{s.score.relevance}/权威\{s.score.authority}/新颖\{s.score.novelty}/可行动\{s.score.actionability}/时效\{s.score.timeliness}），来源 \{s.item.source}\{if s.item.published > 0 { "，\{format_date(s.item.published)}" } else { "" }}\n"
    i += 1
  }
  out
}

///|
test "brief silence when empty" {
  let text = render_brief(
    "2026-12-25",
    [{ source: "HN", ok: true, count: 30, note: "", }],
    [],
    0,
    12,
  )
  assert_true(text.contains("保持沉默"))
  assert_true(text.contains("| HN | 成功 | 30 |"))
}

///|
test "brief lists top with scores" {
  let scored = [
    {
      item: {
        title: "EtherCAT release",
        link: "https://x.com/b",
        summary: "",
        source: "SOEM",
        weight: 3,
      published: 0,
      },
      score: {
        relevance: 20,
        authority: 18,
        novelty: 0,
        actionability: 4,
        timeliness: 20,
      },
    },
  ]
  let text = render_brief("2026-12-25", [], scored, 2, 7)
  assert_true(text.contains("总分 62"))
  assert_true(text.contains("去重丢弃：2"))
  assert_true(text.contains("历史已见跳过：7"))
}
