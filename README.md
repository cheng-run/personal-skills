# personal-skills

个人自建的 Claude Code / Codex 技能集合。每个 skill 在仓库里算一个目录，目录下的 `SKILL.md` 是入口。

安装方式：把本仓库加入 CC-Switch，由它同步到 `~/.claude/skills/` 与 `~/.codex/skills/`。**不要手工复制目录**——副本会与仓库分叉，之后就分不清哪份是真的。

## harness — 最小工程护栏

给新的 Python 项目装一道秒级的提交门。四件套：钩子挂载点、`check.sh`、docstring 结构守卫、两个通用夹具（禁真网络 / 隔离本机环境变量）。

```bash
bash harness/install.sh <目标项目根目录>
```

幂等，已有文件不覆盖。装完需自装依赖：`uv add --dev ruff mypy pytest`。

三条硬规则：代码根靠探测 + `.harness.conf` 配置，不假设 `src/`（探测不到就 FAIL 并提示怎么配）；改动基线必须含与 `main` 的 merge-base；`FAST_TESTS` 为空时明说「尚无守卫」而非算通过。

不预装变异检验、前端档、契约 drift、多档位——它们绑定具体项目，抄过去就是空壳。项目达到升级条件（第二个提交者 / 开始部署 / 测试破百）时 `scripts/check_upgrade.sh` 会提醒，**由你手动决定升不升**。

### 三道门

| 门 | 时机 | 拦不拦 |
| --- | --- | --- |
| 提交门 `scripts/hooks/pre-commit` | `git commit` 前跑 `check.sh fast` | 拦 |
| 收工门 `scripts/stop_gate.ps1` | Claude Code 的 `Stop` 钩子，每轮宣布完成时 | 只提醒，每会话一次 |
| 验收门 | 你亲自跑真实流程后才合 main | 拦 |

收工门补的是提交门管不到的那段：**改了一半就宣布做完**。判据——本会话改过代码，但全程没出现过任何检查痕迹（`check.sh`、`pytest`、`ruff`、`mypy`、`go test` 等命令，或 `N passed` / `All checks passed` 这类收尾行）。装工具（`uv add --dev pytest`）不算跑检查，`cat check.sh` / `grep` 也不算。它读本会话 transcript 而不是问模型「你跑过检查了吗」，因为那是无证据断言。

装法是每台机器一次（不是每项目一次）：把 `scripts/stop_gate.ps1` 拷进 `~/.claude/hooks/`，再在 `~/.claude/settings.json` 的 `hooks.Stop` 加一条 command。注意脚本必须是 **UTF-8 带单个 BOM + CRLF**，否则 PS 5.1 会把它读成乱码。

自带回归测试，检验的是「护栏会不会红」而不是「跑一遍看绿」：

```bash
bash harness/tests/test_install.sh       # 13 条：安装与 check.sh
pwsh harness/tests/test_stop_gate.ps1    # 28 条：收工门
pwsh harness/tests/mutate_stop_gate.ps1  # 8 条变异：把守卫拆掉，用例必须翻红
pwsh harness/tests/check_syntax.ps1      # 解析 + 编码自检，改完 hook 先跑它
```

## evolve — 自进化五节提案

手动触发的自省 skill（`disable-model-invocation: true`，只能由用户主动调用，不会被模型自动选中）。

挖近期的项目记忆与项目文档，产出五节清单交用户逐条裁定：

| 节 | 作用 |
| --- | --- |
| ① 配置提案 | 本期摩擦点 → 全局 `AGENTS.md` / skills |
| ② 清理与退役 | 记忆复检合并 ＋ 死规则检测（路径与记忆名存在性） |
| ③ 全局升格 | 项目文档 → 全局 `AGENTS.md`（跨项目成立的规则） |
| ④ 项目落盘 | 记忆 → 本仓文档（只在本项目成立的规则） |
| ⑤ 复盘报告 | 核查证据，报告已生效版本的适用次数、复发和新副作用 |

几条设计约束：

- **提案阶段零改动**。①②③④ 获批后才落地，⑤ 永远是只读报告。
- **节按目的地切，不按来源切**。想进全局只有 ①③ 两个入口，想进项目只有 ④ 一个入口，所以「这条该落哪」不是判断题。
- **③ 只从项目文档升格，不从记忆直接升格**。项目文档被守卫与复审咬过；记忆里的复现次数只是自述。
- **升格等于搬家**。规则提到全局之后，项目文档里那一行要删掉，不保留副本。
- **行为回放**。全局规则或共享 skill 的行为改动，先用同类场景和原本正常的场景对照现行版与候选版。详见 [evolve 的行为回放](evolve/SKILL.md#行为回放)。
- **落地后复检**。每次手动运行时从现有记录核对已生效版本，只有可定位的实际场景计入结果。[账本与还原检查](evolve/SKILL.md#账本)使用 Node.js 22 或更新版本。

运行目录由 `EVOLVE_DATA_DIR` 指定，默认是 `~/.claude/evolve/`。

| 文件 | 内容 |
| --- | --- |
| `ledger.jsonl` | 兼容旧记录，按提案和版本追加裁定、落地、观察和恢复 |
| `pending.md` | 该落未落的待办，由 SessionStart hook 读出来冒头 |

### 可选配置

| 环境变量 | 用途 | 缺省行为 |
| --- | --- | --- |
| `EVOLVE_BRAIN_DIR` | 外部知识库根目录，读取其中的 `INDEX.md` | 依次查技能源仓根目录的 `.env`、项目根 `AGENTS.md`，均未配置时跳过 |

### 本地私有配置

想在本仓库里留不想公开的内容，用 `*.local.md` 或 `config.local.*` —— 这两类已在 `.gitignore` 里，不会进版本库。

## orchestrate — 多 Agent 按票编排

手动触发（`disable-model-invocation: true`）。以 `implement-spec` 为原型，把同一份 `to-tickets` 票图通过跨 provider 子 Agent（T3 Code 原生 `delegate_task` + `isolation: "worktree"`）推进到单条本地 integration branch。

核心特性：
- 保留 `implement-spec` 原样，取消独立的 `implement-worker` 技能。
- 票源定位顺序：用户参数 → `docs/agents/issue-tracker.md` → 自动探测 `.scratch/*/issues/*.md`（并兜底支持显式传入的目录或单文件清单）；本地未提交/被 gitignore 的票传主工作区绝对路径给子 worktree，读不到立刻报错停止。
- 启动即跑（默认最多 3 个并发 implementer，文件/端口/数据冲突排串行），串行合入 integration branch，结束后异构双轴 `code-review` + 最多 2 轮锁定增量返工（零 Gemini、零 GPT implementer），默认停在本地分支并清理已合入的临时 worktree。
- 只保留 5 条底线护栏：独立 worktree、单写入者、integration branch、统一 `code-review`、同判据连续 2 次修补失败停下。
