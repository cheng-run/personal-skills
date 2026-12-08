# skill 中文映射表

**怎么用**：先判「这个请求需不需要 skill」（`SKILL.md` 的判据），判断需要之后回到本表查具体是哪个。

- `自动` → 你直接用 `Skill` 工具加载它。
- `手动` → 你**调不动**（`disable-model-invocation: true` 会让 `Skill` 工具报错）。做法是在回复里点名建议 `/名称`，等用户自己敲。
- 「可并行 / 可搭配」标的是**同时用**，不是二选一。

---

## ① 调研与取数

| 触发词 | skill | 类型 | 说明 |
|---|---|---|---|
| 调研一下 / 研究一下 / 帮我查清楚 / 搞清楚这个 / 写份调研报告 / 查一下这个技术 / 帮我了解一下 / 查资料 / 找点资料 / 这个 API 怎么用 / 官方文档说了什么 / 有没有权威说法 / 深入查查 / 这块生态怎么样 / 对比几个方案 / 做个技术选型 / **推荐几个 / 推荐某某 / 有什么好的 / 你建议用哪个** | `research` | 自动 | 派后台 agent 读一手资料，落带引用的 md。凡是「推荐」类请求都要先调研再给结论，不许凭记忆直接答 |
| 看这个链接 / 这个帖子 / 这个视频 / 帮我搜 / 查行情 / 查职位 / 小红书 / B站 / YouTube / 雪球 / 这个 UP 主 / 这个博主 / 看看评论 / 取个字幕 / 这个视频讲了啥 / 这人还发过什么 / 搜索一下 / 联网查 / 网上搜 | `agent-reach` | 自动 | 读平台正文、评论、字幕、行情、职位；也是**所有联网取数的默认通道**（内置 WebSearch 已禁用） |
| 有没有能做 X 的 skill / 找个 skill / 装个 skill / 有没有现成的 / 这个功能有没有工具能搞 / 想加个能力 | `find-skills` | 自动 | 找现成可安装的 skill |
| 怎么用Claude / Claude怎么用 / 教程 / 课程 / Claude能干啥 / 想学 / 新手 / 上手 / 学习路线 / 入门 | `academy-guide` | 自动 | 推荐 Claude Academy 课程 |

## ② 文档与 Office

| 触发词 | skill | 类型 | 说明 |
|---|---|---|---|
| 做个表格 / 搞个表 / 完成一个表格 / Excel / 统计一下数据 / 改 xlsx / 数据整理 / 算个汇总 / 做个台账 / 表格里加公式 / 清洗数据 / 这个 CSV 转一下 / 做个清单表 | `xlsx` | 自动 | 电子表格 |
| 做个 Word / 写个文档 / 备忘录 / 报告 / 模板 / 改 docx / 合同 / 简历 / 公函 / 做个说明书 / 把内容整理成文档 / Word 里加目录 / 加页眉页脚 / 批注 | `docx` | 自动 | Word 文档读写改 |
| PPT / 幻灯片 / 演示文稿 / 汇报材料 / 答辩 / 做几页讲讲 / 提案演示 / 讲方案 / 做个演讲 | `pptx` | 自动 | 演示文稿 |
| 处理 PDF / 合并 PDF / 拆 PDF / PDF 转文字 / OCR / 提取 PDF 里的表格 / 给 PDF 加水印 / 加密 PDF / 把文档转 PDF | `pdf` | 自动 | PDF 全流程 |
| 检查文档格式 / 文档有没有问题 / 加图表到 Office / 校验一下这个 docx / 排版对不对 / 这个 Word 打不开 / 要真实渲染效果 / 刷个目录 | `officecli` | 自动 | Office 深度校验与渲染。**可与 `xlsx`/`docx`/`pptx`/`pdf` 搭配**：它们负责生成，它负责渲染与校验 |
| 一起写文档 / 写提案 / 写技术规格 / 决策文档 / 写个方案 / 梳理成文档 / 帮我起草 | `doc-coauthoring` | 自动 | 结构化协作写文档 |
| 周报 / 日报 / 月报 / 汇报 / 公告 / FAQ / 事故报告 / 通知 / 纪要 / 内部沟通 | `internal-comms` | 自动 | 内部沟通模板 |
| 改 AGENTS.md / 改 CLAUDE.md / 写 skill / 改 skill / 给 agent 写说明 | `writing-for-agents` | 自动 | 写给 agent 看的文档 |
| 零散想法先记下来 / 素材先攒着 / 想到什么写什么 | `writing-fragments` | **手动** | 写作第一步：挖原始碎片，不成形 |
| 把这些素材串成一条线 / 理出几个节拍 | `writing-beats` | **手动** | 写作第二步：串成节拍 |
| 写成文章 / 一段段写出来 / 成形 | `writing-shape` | **手动** | 写作第三步：逐段成文 |

## ③ 视觉与前端

| 触发词 | skill | 类型 | 说明 |
|---|---|---|---|
| 做个网站 / 做个界面 / 落地页 / 仪表盘 / 改 UI / 前端设计 / 设计系统 / 看看这个页面 / 重设计 / 优化一下界面 / 动效 | `impeccable` | 自动 | 前端设计与审查主力 |
| 看看审美方向 / 排版建议 / 怎么好看点 | `frontend-design` | 自动 | 补审美与排版一维 |
| 套个配色 / 换个主题 / 换个色调 | `theme-factory` | 自动 | 现成主题与配色 |
| 用 Anthropic 品牌色 / 官方风格 | `brand-guidelines` | 自动 | 官方品牌规范 |
| 做张海报 / 做张图 / 封面设计 / 静态图 / 做张宣传图 | `canvas-design` | 自动 | 静态海报与艺术图 |
| 生成艺术 / 算法艺术 / 粒子 / 流场 / 用代码画图 | `algorithmic-art` | 自动 | p5.js 生成艺术 |
| 做个复杂网页应用 / React 组件 / 多页面 artifact / 带状态管理的页面 | `web-artifacts-builder` | 自动 | 复杂前端 artifact |
| 架构图 / 流程图 / 时序图 / 数据流 / ER / 状态机 / 类图 / 画出来 / 一页讲清楚 / 可视化流程 / 怎么流动 / 调用链 / 系统怎么跑 | `archify` | 自动 | 各类架构/流程/时序图，可交互 HTML |

## ④ 视频与图文

| 触发词 | skill | 类型 | 说明 |
|---|---|---|---|
| 做个视频 / 弄个片子 / 剪辑 / 动画 / 片头 / 说明视频 / 竖屏短片 / 宣传片 / 动起来 | `hyperframes` | 自动 | 视频总入口，先读它 |
| 渲染 / 预览 / 导出视频 / 时间线 / 视频报错了 | `hyperframes-cli` | 自动 | CLI 操作与排错 |
| 现成的转场 / 特效 / 标题模板 / 有没有能直接用的块 | `hyperframes-registry` | 自动 | 约 450 个现成块与组件 |
| 做个 PPT 演示 / 现场讲的那种 / 能翻页的 / 带讲者备注 | `slideshow` | 自动 | 可交互演示 |
| 配乐 / 音效 / 配音 / 找素材图 / 调色 / 图标 / logo / 画面太暗 | `media-use` | 自动 | 视频素材与音频混音 |
| 用我的 Figma 设计做视频 | `figma` | 自动 | Figma → 视频 |
| 把这个视频搬过来 / 转成 HyperFrames / 从 Remotion 迁移 | `remotion-to-hyperframes` | 自动 | 其他工具的视频迁移 |
| 复刻这个视频 / 照着这个做一个 / 模仿这个片子 | `reverse-any-video` | 自动 | 从成品视频反推工程 |
| 做成那种风格的一集 / 学这个风格 / 按这个样式来 | `style-sampling` | 自动 | 套用已知视频风格 |
| 小红书图文 / 公众号封面 / 实况照片 / 三连拼图 / 卡片图 / 封面配图 | `guizang-social-card-skill` | 自动 | 社交媒体图 |
| 给 Slack 做个 GIF / 动图表情 | `slack-gif-creator` | 自动 | Slack 动图 |
| 7 个现成标题/卡片动画（`canopy-part-title` `code-slice-hero` `cuboid-carousel` `frost-sequence-camera-orbit` `glass-shard-title` `orbit-card` `wireframe-portal-title`） | 见 `hyperframes-registry` | 自动 | 各带 1920×1080 规格的 HyperFrames 块 |

## ⑤ 代码与测试

| 触发词 | skill | 类型 | 说明 |
|---|---|---|---|
| 审代码 / 审一下 / 代码审查 / 代码评审 / review / 看看改动 / 这段写得行不行 / 检查这个分支 / 代码有没有问题 / PR 看看 / 提交前看看 | `code-review` | 自动 | 双轴审查（规范 + 规格） |
| 测试先行 / 写测试 / TDD / 红绿重构 / 先写测试再实现 | `tdd` | 自动 | 测试驱动开发 |
| 报错 / 出错 / 跑不起来 / 不工作 / 坏了 / 怎么回事 / 为什么慢 / 为什么卡 / 调试 / debug / bug / 异常 / 崩 / 挂了 / 偶发失败 / 定位问题 | `diagnosing-bugs` | 自动 | 难 bug 与性能回归 |
| 先做个原型试试 / 验证一下这个模型 / 试一下这个思路 | `prototype` | 自动 | 一次性原型 |
| 讨论领域术语 / 写 GLOSSARY / 写 ADR / 这个概念怎么叫 | `domain-modeling` | 自动 | 领域建模 |
| 设计模块接口 / 怎么分模块 / 这个 seam 放哪 / 怎么拆解 | `codebase-design` | 自动 | 深模块设计词汇 |
| 给新项目装护栏 / 搭项目骨架 / 要不要加检查 / harness 脚手架 | `harness` | 自动 | Python 项目护栏 |
| 做个 MCP server / 接外部 API 给 LLM / 给 Claude 加工具 | `mcp-builder` | 自动 | MCP 服务器开发 |
| 加 pre-commit / 配 Husky / lint-staged / 提交前自动检查 | `setup-pre-commit` | 自动 | 提交前钩子 |
| 把测试里的 as 换掉 / shoehorn / 要部分测试数据 | `migrate-to-shoehorn` | 自动 | TS 测试类型迁移 |
| 加 git 安全钩子 / 禁止危险 git 命令 / 别让它乱 push | `git-guardrails-claude-code` | 自动 | git 防护钩子 |
| 建练习目录 / 做课程材料 / 出练习题 | `scaffold-exercises` | 自动 | 教学脚手架 |
| 做个安装向导 / 一步步带我配 / 带我过一遍控制台 | `wizard` | 自动 | 交互式 bash 向导 |
| 测一下这个网页 / 点一下看看 / 截图看看界面 / 前端功能对不对 | `webapp-testing` | 自动 | Playwright 测本地 web 应用 |
| 代码库哪里能重构 / 架构改进建议 / 哪里能深化 | `improve-codebase-architecture` | **手动** | 扫出深化机会并出报告 |
| 配 dependency-cruiser / TS 包做成深模块 / 隐藏实现 | `setup-ts-deep-modules` | **手动** | TS 深模块接线 |
| 写个 PR 描述 / PR body | `pr` | 自动 | 生成 PR 正文 |

## ⑥ 研发流程（matt 套件）

**这一域是成套流程，不确定从哪开始就先 `/ask-matt`。**

| 触发词 | skill | 类型 | 说明 |
|---|---|---|---|
| 下一步做什么 / 该用哪个流程 / 我该干嘛 / 从哪开始 | `ask-matt` | **手动** | 流程路由器，先问它定路线 |
| 开始实现 / 按 spec 写代码 / 动手做吧 | `implement` | **手动** | 照 spec 或票实现 |
| 把 spec 的票实现掉 | `implement-spec` | **手动** | `/to-spec` + `/to-tickets` 之后用 |
| 把这个会话写成 spec / 把刚才讨论的落成规格 | `to-spec` | **手动** | 会话 → 规格，不问问题 |
| 拆成 ticket / 拆任务 / 拆成几步 | `to-tickets` | **手动** | 计划 → 一组可独立做的票 |
| 处理 issue / 分诊 / 整理待办 / 过一遍外部的 PR | `triage` | **手动** | issue 状态机 |
| 这活太大一个会话做不完 / 做个路线图 / 分几轮做完 | `wayfinder` | **手动** | 大会话决策图 |
| 长期目标 / 多 agent 协作跑一个大活 / 一整个会话盯到底 | `chief-of-staff` | **手动** | 单会话协调子代理 |
| 拷问我这个方案 / 逼我想清楚 / 追问到底 / 别让我糊弄过去 / 顺手写 ADR 和术语表 | `grill-with-docs` | **手动** | 追问式压测，边问边落 ADR 与 GLOSSARY |
| 拷问我要做的 workflow 规格 | `loop-me` | **手动** | 针对工作流的追问 |
| 复盘这次会话 | `retro` | **手动** | 回顾 |
| 把会话整理成交接文档 / 写个交接 | `handoff` | **手动** | 交给别的 agent |
| 转给一个后台 agent 继续干 | `claude-handoff` | **手动** | 接手续跑 |
| 没听懂 / 换个说法再讲一遍 / 刚才那段重说 | `wait-what` | **手动** | 重新表述 |
| 教我这个概念 / 讲讲这个 | `teach` | **手动** | 在此工作区内教学 |
| 填个问卷 / 这个决定我做不了 / 让别人来定 | `to-questionnaire` | **手动** | 转成问卷给别人填 |
| 设计软件工厂 / 任务与服务怎么编排 / 自动化流水线怎么搭 | `software-factory` | **手动** | 软件工厂语言 |
| 初始化 matt 技能环境 / 第一次用这套 | `setup-matt-pocock-skills` | **手动** | 首次使用前跑一次 |

## ⑦ 自我维护

| 触发词 | skill | 类型 | 说明 |
|---|---|---|---|
| 该用哪个 skill / 多个 skill 怎么选 / 有 skill 能用吗 | `skill-router` | 自动 | 本表 |
| 做个新 skill / 优化 skill / 测 skill 效果 / skill 不触发 | `skill-creator` | 自动 | skill 开发与评测 |
| 整理记忆 / 产出配置提案 / 自进化 / 规则该改改了 | `evolve` | **手动** | 扫记忆与文档出提案 |
| （无触发词，产出后自动追加追问） | `discernment-nudge` | 自动 | 答案质量追问，每会话最多一次 |
| 查 Claude / LLM 的 API、价格、模型、缓存 | `claude-api` | 自动 | Claude API / SDK 参考 |

---

## 维护条款

新增/改名/删除 skill 后，回本文件补或删对应的行。漏了不会报错，只会在下次碰撞时静默选错。

**`template-skill` 不参与路由**——它是新建 skill 的空模板，描述就写着「Replace with description…」，列进表只会误导。

**连带关系**：
- `research` ∥ `agent-reach`：同一需求下同时用，不是二选一。**并行时两个都要加载**，回复首行写 `skill: research, agent-reach`。`agent-reach` 出数、`research` 出报告。
- `officecli` 可搭配 `docx`/`pptx`/`xlsx`/`pdf`：它们生成，它渲染与校验。
- `grilling` 与 `grill-me` 不单独列：一律走 `grill-with-docs`（它内部调 `grilling` + `domain-modeling`）。

## 死规矩：跑了 CLI 不等于加载了 skill

**只要用到某 skill 的 CLI 命令（`agent-reach`、`officecli`、`playwright-cli` 等），就必须先加载它自己的 skill。** 回复首行要把它列进 `skill: ...` 里。

为什么单列一条（2026-12-07 实测）：做 OpenWrt 调研时首行写的是 `skill: research`，随后直接 `agent-reach web search` 跑了十几次命令——**从没加载过 `agent-reach` 的 SKILL.md**。而那个文件里写着错误码怎么处理（`UPSTREAM_BROKEN` 不循环重试、`NEED_LOGIN` 绝不代登）、哪些平台能读哪些不能。跳过加载等于只拿了工具、没拿规矩，运气好时行为碰巧对，运气不好时就是全屋瞎试。

判据不变：**skill 带的是规则，CLI 只是执行体。**
