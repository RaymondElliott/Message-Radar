# moonbit-radar 信息雷达引擎

把 RSS 信息流变成每天只看 Top 5 的简报：多源抓取、URL 去重、五维打分、
没高分就保持沉默。不是又一个 RSS 阅读器，卖点是去重加打分加沉默。

## 为什么做

收藏和订阅越攒越多，真正值得看的每天就几条。已有 Python 版雷达每天在跑
（29 个源），本项目用 MoonBit 重写成完整产品：单二进制、零第三方依赖、
核心逻辑全带测试。

## 功能（第一阶段已完成）

- RSS 2.0 / Atom 手写子集解析（标题、链接、摘要、CDATA、实体解码）
- URL 规范化去重（去 utm/ref/fbclid/gclid、fragment、尾斜杠）
- 五维打分：相关性 / 权威性 / 新颖性 / 可行动性 / 时效性，各 0-20
- Top N 排序与沉默机制（低于阈值不输出，不凑数）
- Markdown 简报：渠道状态表 + 精选清单 + 分数明细
- 去重状态 JSON 序列化

## 复现

工具链：moon 0.1.20261218 / moonc v1.0.0-rc3（2026-12-25 验证）。

```bash
moon test --target native
# Total tests: 13, passed: 13, failed: 0.

moon run --target native cmd/main -- examples/profinews.xml examples/soem.atom examples/hn.xml
```

示例简报见 `examples/brief-demo.md`（3 个真实公开源，2026-12-25 抓取）。

## 结构

| 文件 | 职责 |
|---|---|
| types.mbt | Item / Source / Score 类型 |
| parse.mbt | RSS/Atom 解析 |
| dedup.mbt | URL 规范化与去重 |
| score.mbt | 五维打分、Top N、沉默 |
| brief.mbt | Markdown 简报渲染 |
| fetch.mbt | HTTP 抓取、去重状态 JSON |
| cmd/main | CLI 入口（本地 feed 文件模式） |

## 已知限制

- `fetch_feed` 走直连 HTTP(S)；代理环境需给 `@http.get` 传 proxy 参数（下一阶段）。
- 解析器是子集：不处理嵌套同名标签、编码声明转换、日期解析（时效分暂按当天计）。
- 去重状态目前是 JSON 序列化函数，落盘与跨期比对在下一阶段接 CLI。

## 许可证

MIT
