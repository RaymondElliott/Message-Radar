# moonbit-radar 信息雷达引擎

把 RSS 信息流变成每天只看 Top 5 的简报：多源抓取、URL 去重、五维打分、
没高分就保持沉默。不是又一个 RSS 阅读器，卖点是去重加打分加沉默。

## 为什么做

收藏和订阅越攒越多，真正值得看的每天就几条。已有 Python 版雷达每天在跑
（29 个源），本项目用 MoonBit 重写成完整产品：单二进制、零第三方依赖、
核心逻辑全带测试。

## 功能

- RSS 2.0 / Atom 手写子集解析（标题、链接、摘要、CDATA、实体解码、摘要 HTML 剥离）
- 日期解析：RSS pubDate（RFC 822）与 Atom updated（ISO 8601）转 epoch 秒，
  时效分按真实年龄计，超期条目（默认 120 天）直接过滤
- URL 规范化去重（去 utm/ref/fbclid/gclid、fragment、尾斜杠）
- 五维打分：相关性 / 权威性 / 新颖性 / 可行动性 / 时效性，各 0-20；
  同分按发布时间新者优先
- Top N 排序与沉默机制（低于阈值不输出，不凑数）
- sources 配置文件批量抓取：单源失败只记状态行，不中断整期；
  自动跟随最多 3 跳重定向
- 跨期去重状态落盘（seen.json）：第二期只报新增，无新增则沉默
- 代理支持：配置项 / --proxy / HTTPS_PROXY 环境变量（MoonBit http
  客户端不读环境变量，CLI 显式传入，含账号密码的代理 URL 可用）
- 参数化：关键词权重、Top N、阈值、超期天数全在配置 JSON，
  命令行可临时覆盖（--top/--threshold/--max-age）
- Markdown 简报：渠道状态表 + 精选清单 + 分数明细 + 发布日期

## 复现

工具链：moon 0.1.20261218 / moonc v1.0.0-rc3（2026-12-25 验证）。

```bash
moon test --target native
# Total tests: 22, passed: 22, failed: 0.

# 本地文件模式（离线，用保存的 feed XML）
moon run --target native cmd/main -- examples/profinews.xml examples/soem.atom examples/hn.xml

# 实时批量抓取 + 跨期去重（连跑两次，第二次应沉默）
moon run --target native cmd/main -- --config sources.example.json --state seen.json
moon run --target native cmd/main -- --config sources.example.json --state seen.json
```

示例简报：`examples/brief-demo.md`（本地文件模式）、
`examples/brief-live.md`（8 个真实公开源实时抓取，2026-12-25）、
`examples/brief-second-run.md`（同状态第二跑，沉默演示）。
配置样例见 `sources.example.json`。

## 结构

| 文件 | 职责 |
|---|---|
| types.mbt | Item / Source / Score 类型 |
| date.mbt | RFC 822 / ISO 8601 日期解析、年龄与日期格式化 |
| parse.mbt | RSS/Atom 解析、摘要 HTML 剥离 |
| dedup.mbt | URL 规范化与去重 |
| score.mbt | 五维打分、超期过滤、Top N、沉默 |
| config.mbt | 配置 JSON 解析（源/关键词/参数，坏配置回退默认） |
| brief.mbt | Markdown 简报渲染 |
| fetch.mbt | HTTP 抓取（代理/重定向）、去重状态 JSON 与跨期过滤 |
| cmd/main | CLI 入口（实时批量抓取 / 本地 feed 文件双模式） |

## 已知限制

- 解析器是子集：不处理嵌套同名标签、非 UTF-8 编码声明转换、
  Atom 多 link 的 rel 区分（取第一个 href）。
- 日期解析不处理 GMT/UTC 以外的命名时区（按 UTC 计）；
  无日期条目保留，时效分按 30 天计。
- 抓取为顺序执行，源很多时总耗时线性增长；无单源超时配置，
  慢源会拖住整期（状态行会如实记录失败）。
- 去重状态只增不减，长期运行 seen.json 会持续变大（当前量级无碍）。

## 许可证

MIT
