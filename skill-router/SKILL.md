---
name: skill-router
description: 技能选型地图。用户用中文提任务请求（查/搜/调研/推荐/做/写/改/审/画/做个表/做个视频/看这个链接）时先读这里，定该加载哪个 skill。
---

# skill-router 技能选型地图

（2026-12-07 两次改写。① 原为 `disable-model-invocation: true`，描述不进上下文、模型够不着；② 原 description 带「同一意图有多个 skill 可接时」这个前置条件，日常单意图请求不满足，等于门没开。现改成任何中文任务型请求都先读这里。2026-12-15 重写 `MAP.md`：按本机 50 个 skill（原有 9 + matt 27 + pstack 14）删旧补新，并加「相近场景裁决表」。）

## 判据：先问要不要，再问是哪个

1. **这个请求需不需要 skill？** 任务型请求基本都需要——纯闲聊、短确认（"好/同意/继续"）、已在 skill 流程内部时不判。
2. **需要就去 `MAP.md` 查是哪个**（`MAP.md` 与本文同目录，50 个 skill 的中文映射表 + 相近场景裁决表）。同一场景有多个候选时，先看裁决表再挑。
3. **自动的**：直接加载。**手动的**：调不动（`Skill` 工具会报 `disable-model-invocation`），在回复里点名建议 `/名称`，等用户敲。
4. **多个 skill 并行时，全部列进首行**：`skill: research, agent-reach`，逗号分隔。

**只跑 skill 的 CLI 命令不算加载 skill**——skill 带的是规则（错误码处理、不代登、不循环重试），命令里没有。用到 `agent-reach`/`officecli`/`playwright-cli` 的 CLI，就必须先加载对应 skill 并写进 `skill:` 行。（2026-12-07 实测：做调研时只加载了 `research`，却直接用 `agent-reach` 跑了十几次命令，它的错误码规则一条没读到。）

## 主力 vs 辅助

一个形态有多个 skill 时，先问「**它能独立做出你要的交付物吗**」：

- **能** → **主力**，同形态多个主力才二选一；
- **不能，只补一个维度**（方向、取数、配色、品牌）→ **辅助**，主力干活时借它那一维。

**判据一句话**：主力选一个；辅助按需借用，不参与"谁赢"。

## 与 ask-matt 的分工

- **本 skill**：「我该用哪个」——选型，含全体 skill 的中文触发词。
- **`/ask-matt`**：「下一步做什么 / 谁调谁 / phase boundary」——matt 那套研发流程的顺序。
- 分工一句话：**单点能力问这里，成套流程问 ask-matt。**


## 维护条款：新增 skill 走哪条路

1. **成套 skill**（matt / pstack 这类多 skill 组合流程）→ 走 cc-switch 统一管理（2026-12-16 起不再走插件市场；`enabledPlugins` 为空）。
2. **个人自建单 skill** → 放 `D:\项目\Personal skills\` 仓，改完推远端，由用户在 cc-switch 更新；不要手改 `~/.cc-switch/skills/` 副本。
3. **cc-switch 不兼容的**（`agent-reach`、`officecli`）→ 官方直装到 `~/.claude/skills/` 兜底。

**名称形态**：50 个 skill 全是平铺目录名——`skill:` 首行与建议命令写 `skill: implement-spec`、`/grill-me`，不带 `mattpocock-skills:` / `pstack:` 插件前缀。

**维护动作**：新增/改名/删除 skill 后，回本文件补或删对应的行。漏了不会报错，只会在下次碰撞时静默选错——这是这份地图唯一的失效方式。
