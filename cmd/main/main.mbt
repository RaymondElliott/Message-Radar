///|
/// Usage: moon run cmd/main -- <feed-file>... 
/// Each file is a saved RSS/Atom XML; source name = file path.
/// Live fetching: see fetch_feed in the library (direct HTTP).
async fn main {
  let argv = @env.args()
  let statuses : Array[@radar.ChannelStatus] = []
  let all : Array[@radar.Item] = []
  for i in 1..<argv.length() {
    let path = argv[i]
    let file = @fs.open(path, mode=ReadOnly)
    let xml = file.text.read_all()
    file.close()
    let items = @radar.parse_feed(xml, { name: path, url: path, weight: 2, })
    statuses.push({
      source: path,
      ok: true,
      count: items.length(),
      note: "local file",
    })
    for it in items {
      all.push(it)
    }
  }
  let (kept, dropped) = @radar.dedup(all)
  let top = @radar.top_n(kept, @radar.default_keywords(), 5, 35)
  println(@radar.render_brief("demo", statuses, top, dropped))
}
