# 一分钟演示走查

演示目标：一分钟讲清三件事——多源抓取加打分出 Top 5、跨期去重、没新闻就沉默。
全部命令在仓库根目录执行，2026-12-25 实测通过。输出为真实运行的文本快照
（`demo-snapshot-run1.md` / `demo-snapshot-run2.md`），非伪造截图；
条目内容随源站更新会变化，结构和结论不变。

## 演示脚本（约 60 秒）

### 第 0 步：开场（10 秒）

讲解词：「订阅源越攒越多，阅读器只会让未读数爆炸。这个工具不做收件箱，
做过滤器：每天扫一遍所有源，只推 Top 5，没值得看的就沉默。
纯 MoonBit，零第三方依赖，先看测试。」

```bash
moon test --target native
# Total tests: 22, passed: 22, failed: 0.
```

### 第 1 步：实时抓取 8 个真实源（20 秒）

讲解词：「样例配置是工业协议领域：PROFINEWS、ODVA、OPC Foundation、
SOEM、CANopenNode 等官方源加社区源。换一份 JSON 就是别的领域雷达。」

```bash
moon run --target native cmd/main -- --config sources.example.json --state seen.json
```

预期输出（真实快照节选，完整版见 `demo-snapshot-run1.md`）：

```text
# 信息雷达简报 2026-12-25

## 渠道状态

| 来源 | 状态 | 条数 | 备注 |
|---|---|---|---|
| PROFINEWS (PI 官方) | 成功 | 10 | https://profinews.com/feed/ |
| ODVA (EtherNet/IP) | 成功 | 10 | https://www.odva.org/feed/ |
| OPC Foundation | 成功 | 2 | https://opcfoundation.org/feed/ |
| SOEM Release (EtherCAT 主站) | 成功 | 6 | ... |
| CANopenNode Release | 成功 | 8 | ... |
| Zephyr RTOS 官方 | 成功 | 10 | ... |
| ROS Discourse | 成功 | 30 | https://discourse.ros.org/latest.rss |
| Hacker News 首页 | 成功 | 30 | https://news.ycombinator.com/rss |

去重丢弃：0 条，历史已见跳过：0 条

## 精选 Top 5

1. [Robotics contractor for hire: ... EtherCAT/CANopen arm integration ...]
   — 总分 74（相关20/权威6/新颖20/可行动8/时效20），来源 ROS Discourse，2026-12-24
2. ...（共 5 条，每条附五维分数明细和发布日期）
```

讲解词：「106 条进来，只出 5 条。每条为什么入选，分数明细写得明明白白：
相关性、权威性、新颖性、可行动性、时效性各 0 到 20。
渠道状态表保证源挂了你能看出来，不会把故障误认成没新闻。」

### 第 2 步：原样再跑一遍——沉默（20 秒）

讲解词：「同一条命令再跑一次。刚才推过的 106 条全部记在状态文件里，
这一期没有新增高分条目，看它怎么说。」

```bash
moon run --target native cmd/main -- --config sources.example.json --state seen.json
```

预期输出（真实快照节选，完整版见 `demo-snapshot-run2.md`）：

```text
去重丢弃：0 条，历史已见跳过：106 条

## 精选 Top 0

本期无高相关新增，保持沉默，不凑数。
```

讲解词：「这就是和阅读器最大的区别：它敢沉默。没推送不是故障，
是它判断今天不值得打扰你。跨期去重加沉默机制，囤积问题从源头消失。」

### 第 3 步：收尾（10 秒）

讲解词：「离线也能复现，仓库里存了真实 feed 文件；
配置、阈值、关键词全外置。代码结构、已知限制、路线图都在 README 里，
限制如实写了：解析器是子集、抓取顺序执行。谢谢。」

```bash
# 离线确定性复现（不依赖网络）
moon run --target native cmd/main -- examples/profinews.xml examples/soem.atom examples/hn.xml
```

## 前后对比材料

| 材料 | 说明 |
|---|---|
| `demo-snapshot-run1.md` | 2026-12-25 实时抓取第一跑完整输出：8/8 源成功，106 条进 Top 5 |
| `demo-snapshot-run2.md` | 同状态第二跑完整输出：跳过已见 106 条，Top 0 沉默 |
| `brief-live.md` | 更早一跑的实时简报（当时 ROS Discourse 301 重定向未跟随、状态行如实记失败；后已修复重定向跟随） |
| `brief-second-run.md` | 同上时期的沉默演示 |
| `brief-demo.md` | 本地文件模式示例简报 |

`brief-live.md` 里那行失败记录是故意保留的：它证明渠道状态表在真实故障时
如实报告，而不是静默吞掉；修复后 `demo-snapshot-run1.md` 中该源已成功。

## 演示翻车预案

- 现场网络不通：切本地文件模式（第 3 步命令），输出结构完全一致，
  沉默机制改用 `brief-second-run.md` 静态展示并说明
- 某源临时挂掉：正好展示渠道状态表，单源失败不中断整期是设计点
- 实时条目与快照不同：正常，源站每天更新；讲结构不讲具体条目
