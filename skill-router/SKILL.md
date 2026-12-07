---
name: skill-router
description: 技能选型地图。用户说「查/搜/调研/看这个链接/做个页面/做个视频/出个文档」等，同一意图有多个 skill 可接时，先读这里定用哪个。
---

# skill-router 技能选型地图

（2026-12-07 改为模型可调：原先手动调用，描述不进上下文；中文触发词因为 skill 描述多为英文。本文件是路由规则的唯一真源，全局 `AGENTS.md` 只留一行指针。）

**只收「光看各 skill 自己的 description 判不出来」的组**——description 已写清的（视频按形态、调试按阶段、造 skill 按动作）不再重复，按 description 走即可。

## 判据：主力 vs 辅助

判"该用哪个"前先分两问：

1. **它能独立做出你要的交付物吗？**
   - **能** → 它是这一形态的**主力**。同一形态若有多个主力，才二选一。
   - **不能，只补一个维度**（方向、主题、取数、品牌）→ **辅助**。辅助不是主力的替代品，是主力做的时候借它补的那一维；它自己交不出完整产物。
2. 辅佐关系实测：这些 skill **互不引用、不会自动互调**——所以"辅助"指的是"你/主力在干活时借它"，不是它被谁写死在流程里。

**判据一句话**：主力选一个；辅助按需借用，不参与"谁赢"。

## 三组真正会混的（名字或描述都像同一件事）

### 调研

- 要一份**系统调研报告**（开放问题、落带引用的 md 进仓）→ 主力 `research`（派后台 agent 读一手资料）
- 只要**某平台的一个数据点**（链接/帖子/字幕/行情/职位）→ 取数 `agent-reach`
- **普通网页**检索/读一篇 → `agent-reach web search` / `web read`；`WebFetch` 末位兜底（它多起一个小模型通读整页，贵）

→ 前两者**并行、不是二选一**：`research` 出报告，同时 `agent-reach` 当取数器（`research` 自己的 SKILL.md 里没写这条接线，实测 grep 零命中，所以由本文件负责把两者接上）。混点在于"都像查资料"，按**交付物是报告还是数据点**分。

→ 内置搜索工具已实测返回空并已被权限禁用（2026-12-07），不要再规划用它。

### 文档与 Office

同一批交付物（docx/pptx/xlsx/pdf）有两条路径，按**要不要 Word 后端能力**选：

- **常规生成 / 读取 / 结构编辑** → `document-skills:*`（python-docx/openpyxl 代码路线）
- **要 Word 真实渲染、刷 TOC、OpenXML 校验、截图核验，或想用一条命令链读写改** → 主力 `officecli`（L1读→L2 DOM改→L3 raw XML，**它也能生成和编辑**，不是只能渲染）

→ 混点在于"都像做文档"。判据不是"生成 vs 渲染"，是"**需要 Word 后端那几样能力吗**"：要 → officecli；纯批量生成 → document-skills。

### 视觉与前端

- 做/改/审一个**前端界面**（网站/落地页/仪表盘/组件/设计系统）→ 主力 `impeccable`
- 只要**审美方向 / 排版判断**（不落整套）→ 辅助 `frontend-design`
- 只**套配色字体** → 辅助 `theme-factory`（现成主题）或 `brand-guidelines`（Anthropic 官方品牌）
- 要**静态海报 / 艺术图**（.png/.pdf）→ 兄弟主力 `canvas-design` 或 `algorithmic-art`

→ 混点在于四个名字都像"做设计"。判据：**只有 impeccable / canvas-design 能独立产出完整界面或静态图**；frontend-design/theme-factory/brand-guidelines 是借来补一维的辅助，不是它们的平级替代。

## 其余各组（description 已够，按它走）

- **视频/图**：要 mp4 → `hyperframes:*`；交互式图/一页解释 → `archify`；静态图表 → `dataviz`。
- **写文档/造 skill/造插件**：造技能并 eval → `skill-creator`（写时参考 `writing-for-agents`）；只改 SKILL.md/AGENTS.md → `writing-for-agents`；造插件 → `plugin-authoring`；找现成 skill → `find-skills`。
- **记忆维护**：合并去重记忆 → `consolidate-memory`；产出配置/清理提案 → `evolve`。
- **调试/测试/审查**：抗首轮/间歇/性能回归 → `diagnosing-bugs`；测试先行改行为 → `tdd`；审 diff/PR → `code-review`。三者由 `implement` 串起来（组合关系见 ask-matt）。

## 与 ask-matt 的分工

- **本 skill 回答"同一活多个 skill 谁赢"**（选型）。
- **"谁调谁 / 下一步做什么 / phase boundary"** 归 `/ask-matt`（流程地图）。
- 区分判据：**"我该用哪个" → 这里；"下一步做什么" → ask-matt。**

## 维护条款：新增 skill 走哪条路

1. **成套、要多个 skill 组合才成流程**（如 matt 的 tdd/to-spec/implement）→ **走插件**。
2. **单 skill** → **放 `D:\项目\Personal skills\` 仓（或 cc-switch 的 skills）**，靠软链给 coding agent 用。插件市场没有、cc-switch 不兼容的（`agent-reach`、`officecli`）→ 官方 skills 直装到 `~/.claude/skills/`；其余能自管的 → cc-switch 统一管理。
3. **官网独有、且 cc-switch/插件都不兼容** → 官方 skills 直装兜底。

**维护动作**：新增/改名/删除 skill 后，回本文件补或删对应的行。漏了不会报错，只会在下次碰撞时静默选错——这是这份地图唯一的失效方式。
