---
name: harness
description: 给一个新 Python 项目装最小工程护栏（提交门 + 结构守卫 + 通用夹具），并提醒项目达到升级条件时该加什么。Use when 用户说「给新项目装护栏」「搭项目骨架」「这个项目要不要加检查」「harness 脚手架」。
---

# harness — 最小工程护栏

一句话：**让新项目第一天就有一道秒级的机械门，其余等真踩坑再补。**

不要一上来装全套。完整的护栏（变异检验、前端档、契约 drift、多档位）是在具体项目里被一次次踩坑逼出来的，抄到没问过那些问题的项目上，只是一堆跑不起来的空壳。

## 装什么

四件，各自解决一个问题：

| 件 | 解决什么 | 为什么是它 |
| --- | --- | --- |
| `scripts/hooks/pre-commit` | 让检查自动发生 | 钩子是唯一不靠人记得的时机；4 行转发壳，逻辑在 check.sh |
| `scripts/check.sh` | 秒级提交门 | 判据固定在最后一行，`\| tail` 也骗不了人 |
| `scripts/check_docstring_shape.py` | f-string 冒充 docstring | Python 不把它当 docstring，所有静态检查都不报 |
| `tests/conftest.py` 两个夹具 | 禁真网络、隔离本机环境变量 | autouse，不写就等于没有；忘了用的用例永远是多数 |

**不给**：变异检验（没有守卫可变异）、前端档（没有前端）、契约 drift（没有契约）、`full`/`lint`/`types` 分档（新项目里它们和 `fast` 跑同一批东西）。

## 装法

```bash
bash install.sh <目标项目根目录>
```

幂等：已存在的文件跳过且明说，不覆盖。`AGENTS.md` 已有就绝不覆盖——那通常是人工写的。

装完要用户自己装依赖（**不代装**）：

```bash
uv add --dev ruff mypy pytest
```

## 三道门，别混

| 门 | 时机 | 谁管 | 拦不拦 |
| --- | --- | --- | --- |
| 提交门 | `git commit` 前 | `scripts/hooks/pre-commit` → `scripts/check.sh fast` | 拦 |
| 收工门 | agent 每轮宣布完成时 | Claude Code 的 `Stop` 钩子 → `scripts/stop_gate.ps1` | 只提醒 |
| 验收门 | 合 main 前 | 用户亲自跑真实流程 | 拦 |

收工门补的是提交门管不到的那段：**改了一半就宣布做完**。判据一句话——本会话改过代码（`src/`/`tests/`/`scripts/` 段，或 git 仓库里的代码文件），但全程没出现过任何检查痕迹。每会话只报一次。

「检查痕迹」两边任一成立即可：

| 面 | 判据 | 反例（**不算**跑过） |
| --- | --- | --- |
| 命令 | `check.sh` / `pytest` / `py.test` / `ruff` / `mypy` / `pyright` / `tox` / `nox` / `go test` / `cargo test\|check\|clippy` / `npm\|pnpm\|yarn test` / `make test\|check\|lint` / `pre-commit run` | `uv add --dev pytest`、`pip install ruff`（装工具不是跑） |
| 输出 | `[check]` 判据行、`N passed` / `N failed`、`All checks passed`、`Found N errors`、`go test` 的 `ok <pkg>`、`test result: ok` | `cat scripts/check.sh`、`grep passed log`、`echo "... 5 passed ..."`（展示/回显不是跑） |

为什么不只认 `check.sh`：FlowGate 这类项目有完整的 `[tool.pytest.ini_options]` 和 ruff 依赖，**根本没有 check.sh**。2026-11-29 验收时它每会话必报——一道永远响的门等于没有门。

命令清单只在 `stop_gate.ps1` 的一行里维护（`$checkCmd`），加新工具只改那一处。

它读的是本会话 transcript，不问模型「你跑过检查了吗」——那是无证据断言。

### 装（每台机器一次，不是每项目一次）

```powershell
Copy-Item scripts\stop_gate.ps1 "$env:USERPROFILE\.claude\hooks\stop_gate.ps1"
```

再往 `~/.claude/settings.json` 的 `hooks.Stop` 里加一条：

```json
{ "type": "command", "command": "powershell",
  "args": ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
           "C:\\Users\\<你>\\.claude\\hooks\\stop_gate.ps1"], "timeout": 20 }
```

**编码有坑**：PS 5.1 把无 BOM 的 UTF-8 当 ANSI 读，中文注释会变成乱码并报
`# : The term '<BOM>#' is not recognized`。文件必须是 **UTF-8 带单个 BOM + CRLF**。

装完跑 `tests/check_syntax.ps1`（解析与编码）、`tests/test_stop_gate.ps1`（28 条用例）、`tests/mutate_stop_gate.ps1`（8 条变异），三条都绿才算装上。

**先跑 check_syntax**：PS 解析失败时钩子整条静默失效，而用例会一次全红给你无关的报错。2026-11-29 我把 `["']` 塞进单引号字符串，PS 在第二个 `'` 处截断，28 条全 ParserError —— 那次是真被这条自检拦住的。

## 三条硬规则

1. **代码根靠探测 + 配置，不假设 `src/`。** `src/` 只是众多 Python 布局之一：FlowGate 是 `app/ billing/ keys/ …` 七个平级包，智能文档问答助手是 `agent/ memory/ rag/ server/`，都没有 `src/`。写死 `src/` 会让这两类项目要么凭空多一个空目录，要么检查只扫空目录而「绿」。安装时探测结果写进 `.harness.conf`，可随时手改。
2. **探测不到代码根就 FAIL，理由是「不知道查哪里」。** 可操作的提示比安静的假绿有用；但别把「必须有某个特定目录」当成规则。
3. **改动基线必须含「与 main 的 merge-base」。** 只用 `git diff HEAD` 在提交后会变空，守卫静默跳过、发假绿。
4. **`FAST_TESTS` 为空时明说「尚无守卫」，不算通过。** 空集合和通过是两件事。

## 分级：提醒，不自动升级

新项目只装最小集。达到下面任一条件时**提醒用户**，由用户手动决定升不升：

| 信号 | 怎么判 | 该加什么 |
| --- | --- | --- |
| 出现第二个提交者 | `git shortlog -sn` 作者数 > 1 | CI（本地钩子管不住别人） |
| 开始部署 | 有 `Dockerfile` / 部署配置 / release tag | `full` 档 + `clean` 档 |
| 测试破百 | `pytest --collect-only -q \| tail -1` | 分档：秒级 vs 全量 |
| 踩过一次事故 | 人记的 | 把那次事故写成守卫或测试 |

前三条可机械扫（见 `scripts/check_upgrade.sh`），第四条只能靠人记。

**不做自动升级**：自动触发要先定义「规模」这个量，而它多半会变成又一条要维护的规则。提醒到位即可。

## 为什么有的档位没有

`full`、`lint`、`types`、`coverage`、`mutate`、`clean` 这些在完整项目里各有明确职责，但新项目里：

- 没有 `mutation_check.py` 的 `MUTATIONS` 表（那是在具体项目里攒了几个月的产物），`mutate` 无从谈起；
- 没有前端，`frontend` 档没有输入；
- 没有契约文件，drift 检查没有比对对象；
- 测试量还小，`fast` 和 `full` 跑的是同一批东西。

等这些前提出现，再按「分级」那节加。

## 验证

改完本 skill 后跑：

```bash
bash tests/test_install.sh            # 13 条：安装与 check.sh 的守卫
pwsh tests/test_stop_gate.ps1         # 28 条：收工门的行为
pwsh tests/mutate_stop_gate.ps1       # 8 条：把守卫拆掉，用例必须翻红
pwsh tests/check_syntax.ps1           # 解析 + 编码自检（改完 hook 先跑它）
```

它们检验的是「护栏会不会红」，不是「跑一遍看绿」——每条用例都扰动一个来源，断言结果变红。守卫改动后必须跑，绿了才算数。

收工门的变异验证尤其不能省：它的判据是「本会话有没有出现过 `[check]`」，最容易被读到的字面量骗过去（读一次 `check.sh` 源码就含有 `[check] ${MODE}: PASS`）。2026-11-29 开发时就因为没配对 `tool_use.id`，把「没跑过」判成「跑过了」。**先测再定**这个教训在本门上是原样复现的。
