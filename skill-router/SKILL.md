---
name: skill-router
description: 技能选型全量地图。同一意图有多个 skill 都能接时，查这里定用哪个。用户手动调用。
disable-model-invocation: true
---

# /skill-router 技能选型地图

AGENTS.md 的「skill 选型消歧」只列最高频的三组，这里是全量版：**同类意图、多个 skill 都够得着时，谁赢**。

## 只管消歧，不管流程

**本 skill 回答"同一活多个 skill 谁赢"。** 两类问题不在这里：

- **谁调谁**（流程编排）：`implement` 驱动 `tdd` 写测试再跑 `code-review`、`grilling→to-spec→to-tickets` 这条主线——归 `/ask-matt`（它是流程地图）。
- **怎么连**（组合关系）：一个 skill 把另两个当积木用，没有歧义，不需裁决。

区分判据：**"我该用哪个"→ 查这里；"下一步做什么"→ 查 ask-matt。**

## 消歧组

### 调研（读什么决定用谁）

| 意图 | 用 | 不用 |
|---|---|---|
| 读某个具体平台的内容：小红书/B站/Twitter/X/Reddit/YouTube 字幕/GitHub/V2EX/雪球行情/LinkedIn/Boss 职位/小宇宙 | `agent-reach` | `research`（它不直连平台，只是派后台 agent 查资料） |
| 查一个开放问题，要落一份带引用的 md 进仓 | `research`（matt） | `agent-reach`（只读平台，不落研究笔记） |
| 普通网页检索/读一篇网页 | 内置 WebSearch / WebFetch | 两者都可省去 |

取网页成本排序（同 AGENTS.md「🔎 调研」节，此处不重复其正文）：能本地查就本地 → `agent-reach` → `curl` → 最后才 WebFetch。

### 文档与 Office

| 意图 | 用 |
|---|---|
| 生成/读取/改 docx、pptx、xlsx、pdf | `document-skills:*`（docx/pdf/pptx/xlsx） |
| 要 Word 真实渲染、刷新 TOC、版面校验、截图核验 | `officecli`（`document-skills` 用 python-docx/openpyxl，走不了 Word 后端） |
| 把一篇内容排成社交卡/公众号封面/Live Photo | `guizang-social-card-skill` |

### 视觉与前端

| 意图 | 用 |
|---|---|
| 设计/重构整套 UI、落地页、仪表盘、设计系统 | `impeccable` |
| 只要审美方向、排版判断（不落完整设计系统） | `frontend-design` |
| 只套 Anthropic 品牌色与字体 | `brand-guidelines` |
| 只套一套现成主题到产物（HTML/幻灯片/报告） | `theme-factory` |
| 纯海报/艺术图/算法生成视觉 | `canvas-design` / `algorithmic-art` |

### 视频与图（形态先定，赢家就定）

| 交付物 | 用 |
|---|---|
| mp4 / 动效视频文件、字幕、剪辑 | `hyperframes:*`（渲染成视频） |
| 交互式架构图/流程图/一页解释，可导出图/SVG/WebM | `archify` |
| 静态图、社交卡、Plotly/d3/Recharts 图表 | `dataviz` / `canvas-design` |
| 复刻一个已有视频 / 换成某风格做一集 | `reverse-any-video` / `style-sampling`（hyperframes 内） |

### 写文档 / 造 skill / 造插件

| 意图 | 用 |
|---|---|
| 写/改给 agent 读的文档：SKILL.md、AGENTS.md、被指针引用的文档 | `writing-for-agents` |
| 从零造一个新 skill 并做 eval | `skill-creator` |
| 造/改一个改 Claude 界面或行为的插件（主题、panel、hook、slash command） | `plugin-authoring` |
| 找一个可安装的现成 skill | `find-skills` |

### 记忆维护

| 意图 | 用 |
|---|---|
| 合并去重记忆文件、修过时事实、清理索引 | `consolidate-memory` |
| 扫记忆与项目文档、产出配置/清理/升格提案 | `evolve`（手动，`/evolve`） |

### 调试 / 测试 / 审查（按阶段，不按技能名）

| 阶段 | 用 |
|---|---|
| 抗首轮、间歇性 flake、性能回归——先建能红的反馈回路再修 | `diagnosing-bugs` |
| 已定位、要测试先行地改一个行为 | `tdd` |
| 审一段 diff / 一个 PR 是否达标 | `code-review` |

> 注：这三者由 `implement` 串起来（组合关系，见 ask-matt），此处只说明"单用某个时选谁"。

## 维护条款：新增 skill 走哪条路

新增 skill 时按形态分三岔，别默认全塞插件：

1. **成套、要多个 skill 组合才成流程**（如 matt 那套 tdd/to-spec/implement）→ **走插件**，按套管理。
2. **单 skill** → **放 `D:\项目\Personal skills\` 仓（或 cc-switch 的 skills）**，靠软链给 coding agent 用。追求长期更新、插件市场没有的（`agent-reach`、`officecli`）→ 官方 skills 直装到 `~/.claude/skills/`；其余能自管的 → cc-switch 统一管理。
3. **官网独有、且 cc-switch/插件都不兼容** → 官方 skills 直装兜底。

**维护动作**：新增/改名/删除任何 skill 后，回本文件补或删对应的消歧行。漏了不会报错，只会在下次碰撞时静默选错——这是这份地图唯一的失效方式，也是它必须被改的原因。

## 相关

- 流程与阶段决策（谁调谁、下一步做什么、phase boundary）：`/ask-matt`
- 最高优先级的"动手前必查 skills"入口：`AGENTS.md`「⚡ 最高优先级规则」
