# skill 中文映射表

**怎么用**：先判「这个请求需不需要 skill」（`SKILL.md` 的判据），判断需要之后回到本表查具体是哪个。同一场景有多个候选时，先看文末的「相近场景裁决表」。

- `自动` → 你直接用 `Skill` 工具加载它。
- `手动` → 你**调不动**（`disable-model-invocation: true` 会让 `Skill` 工具报错）。做法是在回复里点名建议 `/名称`，等用户自己敲。
- 「可并行 / 可搭配」标的是**同时用**，不是二选一。
- `skill:` 首行与 `/名称` 都写**平铺目录名**（如 `skill: implement-spec`），不带 `mattpocock-skills:` / `pstack:` 插件前缀——插件已卸载，50 个 skill 全部由 cc-switch 软链安装。

（2026-12-15 重写：对应本机 50 个 skill——原有 9 个 + matt 27 个 + pstack 14 个；删除了已卸载 skill 的旧条目，pstack 按能力分散归域，不单列专区。）

---

## ① 调研与理解

| 触发词 | skill | 类型 | 说明 |
|---|---|---|---|
| 调研一下 / 研究一下 / 帮我查清楚 / 搞清楚这个 / 写份调研报告 / 查一下这个技术 / 帮我了解一下 / 查资料 / 找点资料 / 这个 API 怎么用 / 官方文档说了什么 / 有没有权威说法 / 深入查查 / 这块生态怎么样 / 对比几个方案 / 做个技术选型 / **推荐几个 / 推荐某某 / 有什么好的 / 你建议用哪个** | `research` | 自动 | 派后台 agent 读一手资料，落带引用的 md。凡是「推荐」类请求都要先调研再给结论，不许凭记忆直接答 |
| 看这个链接 / 这个帖子 / 这个视频 / 帮我搜 / 查行情 / 查职位 / 小红书 / B站 / YouTube / 雪球 / 这个 UP 主 / 这个博主 / 看看评论 / 取个字幕 / 这个视频讲了啥 / 这人还发过什么 / 搜索一下 / 联网查 / 网上搜 | `agent-reach` | 自动 | 读平台正文、评论、字幕、行情、职位；也是**所有联网取数的默认通道**（内置 WebSearch 已禁用） |
| 这个是怎么跑的 / 这段代码流程 / 架构是怎样的 / 这个模块干嘛的 / 该放哪一层 / 哪个包负责 / 谁拥有它 / 改代码前先弄懂 | `how` | **手动** | 只读探路，讲清子系统架构、运行流程与归属（看现状） |
| 为什么这么写 / 当初为什么选它 / 这个设计的来由 / 为什么有这个阈值 / 回归原因 / 事故复盘 | `why` | **手动** | 查 commit / PR 讨论 / 记录，引作者原话，推断明确标注 |
| 复述一下我的目标 / 你听懂了吗 / 先说说你要解决什么 | `in-your-own-words` | **手动** | 让 agent 用自己的话复述目标与要解决的问题，开工前对齐 intent |
| 把需求打磨一下 / 写深一点 / 帮我改改 prompt | `sharpen` | **手动** | 把任务改「深」不改「大」，重写 prompt（不执行） |
| 我想做的这个叫什么 / 有没有更专业的叫法 / 换个角度描述 | `reframe` | **手动** | 用专家词和邻域同构术语重写你的描述 |
| 教我这个概念 / 讲讲这个 / 想学 | `teach` | **手动** | 在此工作区内教学 |

## ② 文档与写作

| 触发词 | skill | 类型 | 说明 |
|---|---|---|---|
| 做个表格 / Excel / 改 xlsx / 做个 Word / 备忘录 / 改 docx / PPT / 幻灯片 / 处理 PDF / 检查文档格式 / 加图表到 Office / 排版对不对 / 要真实渲染效果 | `officecli` | 自动 | Office 文档（docx/xlsx/pptx）创建、分析、校对、修改 |
| 写文档 / 写 RFC / 写 README / 写 PR 描述 / 写 commit message / 审一下文档规不规范 | `technical-writing` | **手动** | 分层技术写作标准：Diátaxis 结构 + Google 风格 + STE 指令规则 + Global English |
| 去 AI 味 / 说人话 / 别那么像 AI 写的 / 润色 / 收紧这段文字 | `unslop` | **手动** | 按带编号规则清单删 AI 腔，适用于任何写作（含 agent 自己的回复） |
| 删掉给 agent 看的冗余文字 / 审计 CLAUDE.md 的散文 / 规则该用代码强制 | `no-prose` | **手动** | 审计 agent-facing 散文：可强制的规则换成代码/类型/lint/测试，余下按盲测消融删减 |
| 改 AGENTS.md / 改 CLAUDE.md / 写 skill / 改 skill / 给 agent 写说明 | `writing-for-agents` | 自动 | 写给 agent 看的文档 |
| 没听懂 / 换个说法再讲一遍 / 刚才那段重说 | `wait-what` | **手动** | 上一条没听懂：补上下文、用简化技术英语和 GLOSSARY 重讲 |

## ③ 视觉与图示

| 触发词 | skill | 类型 | 说明 |
|---|---|---|---|
| 做个网站 / 做个界面 / 落地页 / 仪表盘 / 改 UI / 前端设计 / 设计系统 / 看看这个页面 / 重设计 / 优化一下界面 / 动效 | `impeccable` | 自动 | 前端设计与审查主力 |
| 架构图 / 流程图 / 时序图 / 数据流 / ER / 状态机 / 类图 / 画出来 / 一页讲清楚 / 可视化流程 / 怎么流动 / 调用链 / 系统怎么跑 | `archify` | 自动 | 各类架构/流程/时序图，可交互 HTML |
| 小红书图文 / 公众号封面 / 实况照片 / 三连拼图 / 卡片图 / 封面配图 | `guizang-social-card-skill` | 自动 | 社交媒体图 |

## ④ 代码、测试与验证

| 触发词 | skill | 类型 | 说明 |
|---|---|---|---|
| 审代码 / 审一下 / 代码审查 / 代码评审 / review / 看看改动 / 这段写得行不行 / 检查这个分支 / 代码有没有问题 / PR 看看 / 提交前看看 | `code-review` | 自动 | 双轴审查（规范 + 规格） |
| 测试先行 / 写测试 / TDD / 红绿重构 / 先写测试再实现 | `tdd` | 自动 | 测试驱动开发 |
| 报错 / 出错 / 跑不起来 / 不工作 / 坏了 / 怎么回事 / 为什么慢 / 为什么卡 / 调试 / debug / bug / 异常 / 崩 / 挂了 / 偶发失败 / 定位问题 | `diagnosing-bugs` | 自动 | 难 bug 与性能回归 |
| 先做个原型试试 / 验证一下这个模型 / 试一下这个思路 | `prototype` | 自动 | 一次性原型 |
| 讨论领域术语 / 写 GLOSSARY / 写 ADR / 这个概念怎么叫 | `domain-modeling` | 自动 | 领域建模 |
| 设计模块接口 / 怎么分模块 / 这个 seam 放哪 / 怎么拆解 | `codebase-design` | 自动 | 深模块设计词汇 |
| 拷问我 / 压力测试一下这个想法 / 逼我想清楚（底层引擎，见裁决表） | `grilling` | 自动 | 拷问引擎；要落 ADR/术语表时用户敲 `/grill-with-docs` |
| 给新项目装护栏 / 搭项目骨架 / 要不要加检查 / harness 脚手架 | `harness` | 自动 | Python 项目护栏 |
| 写个 PR 描述 / PR body | `pr` | 自动 | 生成 PR 正文 |
| 做个安装向导 / 一步步带我配 / 带我过一遍控制台 | `wizard` | 自动 | 交互式 bash 向导 |
| 代码库哪里能重构 / 架构改进建议 / 哪里能深化 | `improve-codebase-architecture` | **手动** | 扫出深化机会并出报告，再拷问选中的那个 |
| 这个改动会影响什么 / 会不会炸到别处 / 这次改动安全吗 / 小 diff 不放心 | `blast-radius` | **手动** | 改动前查波及面，跑真实代码证明安全前提 |
| 测一下性能 / 提速了多少 / 基准数据可信吗 / 跑了个 benchmark | `benchmark-checklist` | **手动** | 报或信任何性能数字前的 7 问 |
| 老是犯同一个错 / agent 又绕过了 X / 把这条纠正固化下来 / 别再犯 | `correct` | **手动** | 把仓库内反复错误在最高层做成不可能（架构→类型→lint→测试→文档） |
| 给这个项目建个验证技能 / 让 agent 像用户一样跑 app 并留证 / verify 技能 | `create-verification-skill` | **手动** | 生成项目内 `verify-<app>` 验证技能 |
| 审计 verify 技能 / 维护验证技能与功能地图 | `maintain-verification-skill` | **手动** | 定期审计 verify 技能与 feature map |

## ⑤ matt 研发流程

**这一域是成套流程，不确定从哪开始就先 `/ask-matt`。**

| 触发词 | skill | 类型 | 说明 |
|---|---|---|---|
| 下一步做什么 / 该用哪个流程 / 我该干嘛 / 从哪开始 | `ask-matt` | **手动** | 流程路由器，先问它定路线 |
| 初始化 matt 技能环境 / 第一次用这套 | `setup-matt-pocock-skills` | **手动** | 每仓库首次使用前跑一次 |
| 拷问我这个方案 / 逼我想清楚 / 追问到底 / 别让我糊弄过去 / 顺手写 ADR 和术语表 | `grill-with-docs` | **手动** | 追问式压测，边问边落 ADR 与 GLOSSARY |
| 想对齐一下想法 / 轻量拷问 / 先别落文档 | `grill-me` | **手动** | 纯拷问，不写 ADR/术语表 |
| 把这个会话写成 spec / 把刚才讨论的落成规格 | `to-spec` | **手动** | 会话 → 规格，不问问题 |
| 拆成 ticket / 拆任务 / 拆成几步 | `to-tickets` | **手动** | 计划 → 一组可独立做的票 |
| 开始实现 / 按 spec 写代码 / 动手做吧 | `implement` | **手动** | 照 spec 或票实现 |
| 把 spec 的票实现掉 | `implement-spec` | **手动** | `/to-spec` + `/to-tickets` 之后用 |
| 处理 issue / 分诊 / 整理待办 / 过一遍外部的 PR | `triage` | **手动** | issue 状态机 |
| 这活太大一个会话做不完 / 做个路线图 / 分几轮做完 | `wayfinder` | **手动** | 大会话决策图 |
| 复盘这次会话 | `retro` | **手动** | 回顾并提出改进 |
| 把会话整理成交接文档 / 写个交接 | `handoff` | **手动** | 交给别的 agent |
| 填个问卷 / 这个决定我做不了 / 让别人来定 | `to-questionnaire` | **手动** | 转成问卷给别人填 |

## ⑥ 维护与自用

| 触发词 | skill | 类型 | 说明 |
|---|---|---|---|
| 该用哪个 skill / 多个 skill 怎么选 / 有 skill 能用吗 | `skill-router` | 自动 | 本表 |
| 整理记忆 / 产出配置提案 / 自进化 / 规则该改改了 | `evolve` | **手动** | 扫记忆与文档出提案 |
| 有没有能做 X 的 skill / 找个 skill / 装个 skill / 有没有现成的 | `find-skills` | 自动 | 找现成可安装的 skill |
| 我上次说话后发生了什么 / 现在到哪了 / 汇报进展 / 等我拍板的事 | `ketchup` | **手动** | 大白话+小图汇报进展，列出每个待你决策的事项 |

---

## 相近场景裁决表

| 你要干的事 | 选它 | 不选 / 说明 |
|---|---|---|
| 看懂代码怎么跑（现状） | `how` | 不是 `research`（那是外部资料），不是 `why`（那是历史原因） |
| 查为什么这样设计（历史） | `why` | 记录里没有就写「记录没回答」，不编 |
| 查外部资料 / 官方文档 | `research` + `agent-reach` | 并行加载，两个都写进首行 |
| 已有报错/变慢的故障 | `diagnosing-bugs` | 不是 `how` 或 `prototype` |
| 开工前确认理解对不对 | `in-your-own-words` | 先复述再动手 |
| 需求不够深 | `sharpen` | 它只重写 prompt，不执行任务 |
| 叫不出名字 / 描述不准 | `reframe` | 输出术语与重写后的描述 |
| 拷问方案（轻量、不落文档） | `grill-me` | 要落 ADR/术语表选 `grill-with-docs` |
| 拷问并落 ADR/术语表 | `grill-with-docs` | 模型自动能加载的是 `grilling`（底层引擎），它不会自动落文档 |
| 仓库里反复犯同一个错 | `correct` | 跨会话规则/记忆更新用 `evolve` |
| 去 AI 味 | `unslop` | 技术写作标准用 `technical-writing` |
| 技术文档 / PR 描述 / RFC | `technical-writing` | 不是 `unslop`（只管去味） |
| 删 agent 文档里的冗余散文 | `no-prose` | 写/改 skill、CLAUDE.md 用 `writing-for-agents` |
| 写/改 SKILL.md、AGENTS.md、CLAUDE.md | `writing-for-agents` | — |
| 汇报进展 + 待决事项 | `ketchup` | 交接给下个会话用 `handoff` |
| 建项目内验证技能 | `create-verification-skill` | 定期审计用 `maintain-verification-skill` |
| 改动前评估会炸到哪 | `blast-radius` | 已有故障用 `diagnosing-bugs` |
| 报性能数字前先验 | `benchmark-checklist` | 可与 `blast-radius` 搭配 |
| 流程顺序 / 下一步 | `ask-matt` | 单点能力选型用本表 |

---

## 维护条款

新增/改名/删除 skill 后，回本文件补或删对应的行。漏了不会报错，只会在下次碰撞时静默选错。

**当前基数（2026-12-15）**：50 个 = 原有 9 个（含本 skill）+ matt 27 个 + pstack 14 个；其中自动 19 个、手动 31 个。增减后请更新这两个数字。

**个人自建 skill**（`skill-router`、`evolve`、`harness`）的真身在 `D:\项目\Personal skills` 仓库：在仓库里改、推远端，再由用户在 cc-switch 里更新——不要手改 `~/.cc-switch/skills/` 副本。

**连带关系**：
- `research` ∥ `agent-reach`：同一需求下同时用，不是二选一。**并行时两个都要加载**，回复首行写 `skill: research, agent-reach`。`agent-reach` 出数、`research` 出报告。
- `grilling` 是自动触发的底层拷问引擎；`grill-me`、`grill-with-docs` 是手动入口，模型只能建议用户敲。
- 手动 skill 一律如此：在回复里点名 `/名称`，由用户自己敲。

## 死规矩：跑了 CLI 不等于加载了 skill

**只要用到某 skill 的 CLI 命令（`agent-reach`、`officecli`、`playwright-cli` 等），就必须先加载它自己的 skill。** 回复首行要把它列进 `skill: ...` 里。

为什么单列一条（2026-12-07 实测）：做 OpenWrt 调研时首行写的是 `skill: research`，随后直接 `agent-reach web search` 跑了十几次命令——**从没加载过 `agent-reach` 的 SKILL.md**。而那个文件里写着错误码怎么处理（`UPSTREAM_BROKEN` 不循环重试、`NEED_LOGIN` 绝不代登）、哪些平台能读哪些不能。跳过加载等于只拿了工具、没拿规矩，运气好时行为碰巧对，运气不好时就是全屋瞎试。

判据不变：**skill 带的是规则，CLI 只是执行体。**
