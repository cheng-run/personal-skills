#!/usr/bin/env bash
# 秒级提交门：只查「这次改动」的代码，判据是最后一行。
#
# 为什么判据要固定在最后一行：`cmd | tail -3` 的退出码是 tail 的 0，不是检查的。
# 2026-11-01 漏看一次 collection error；2026-11-14 又实测 rebase 后没读判据行，
# 锚点红被当成绿。让最后一行自己带 PASS/FAIL，就不用再记那串 PIPESTATUS。
#
# 这是从 MiniMax-H3-prompt/scripts/check.sh 瘦出来的最小版，只留 fast 一档。
# 完整版还有 full / lint / types / coverage / mutate / clean 等档，是项目长到
# 一定规模后按需加的；新项目一开始没有前端、变异表、契约，多出来的档跑的是
# 同一批东西，加了只是让检查变慢。
# -E 让 trap ERR 在函数/子 shell 里也生效；-e 让任何命令失败就退出。
#
# 两个都不能省：少了 -e，守卫返回 1 后脚本继续往下跑，最后照样打印 PASS——
# 2026-11-29 实测，docstring 守卫抓到 f-string 但因为缺 -e 被判成 PASS。
# 少了 -E，函数内部的失败逃过 trap。原项目用的是 set -Eeuo pipefail。
set -Eeuo pipefail

MODE="${1:-fast}"

# 解释器：默认走 uv run（跨平台、自带环境解析）；设了 PYTHON 就用它。
# 不写死 .venv/Scripts/python.exe —— 那是 Windows 专属路径，换台机器就断。
py() {
  if [ -n "${PYTHON:-}" ]; then
    "$PYTHON" "$@"
  else
    uv run python "$@"
  fi
}

# 改动集合 = 与主干的 diff + 与 HEAD 的 diff + 未跟踪文件，三者取并。
#
# 只用 `git diff HEAD` 会在提交之后变空，守卫静默跳过、发出假绿
# （2026-11-14 #253 实测：提交后跑 fast 全绿，拆回 main 跑 full 才炸出三处类型错）。
# 所以基线必须含「与 main 的 merge-base」。
changed_paths() {
  local base
  # 首次提交前没有 merge-base，改动就是「所有未跟踪 + 已暂存文件」。
  # 不能报错：否则钩子拦住让 main 出生的那次提交。也不能静默返回空——
  # 空集合会让下游跳过大半检查，所以这里显式列出全部文件。
  if ! base=$(git merge-base HEAD main 2>/dev/null); then
    git ls-files --others --exclude-standard -- "$@"
    git diff --name-only --diff-filter=ACMR HEAD -- "$@" 2>/dev/null
    return 0
  fi
  {
    git diff --name-only --diff-filter=ACMR "$base" HEAD -- "$@"
    git diff --name-only --diff-filter=ACMR HEAD -- "$@"
    git ls-files --others --exclude-standard -- "$@"
  } | sort -u
}

# 没有 main 分支就直接失败，不静默退化。
#
# 为什么必须放在顶层、不能只在 changed_paths 里 exit：`$(changed_paths ...)`
# 是子 shell，里面的 exit 只结束子 shell，父脚本照跑；调用点的 `|| true`
# 又会把非零状态吃掉。2026-11-29 本仓库自己的回归用例 5 抓到了这个形态——
# 守卫静默退化成永远绿。
#
# 分支尚未出生（仓库还没有任何提交）时放行：否则钩子会拦住让 main 出生的那次
# 提交，形成死锁——2026-11-29 实测，新项目第一次 commit 就卡在这里。
# 判定用「有没有 HEAD」而不是「分支是否可解析」，两者在空仓库上表现不同。
if git rev-parse --verify --quiet HEAD >/dev/null; then
  if ! git branch --list --format='%(refname:short)' main | grep -qx main; then
    echo "[check] ${MODE}: FAIL（找不到 main 分支，无法确定改动基线）" >&2
    echo "  若主干叫别的名字，改本文件的 main 字样；若还没有 main，先建一个。" >&2
    exit 2
  fi
fi

# 代码根：从 .harness.conf 读，没有就当场探测。
#
# 为什么不能写死 src/：src-layout 只是众多 Python 布局之一。实测过的反例——
# FlowGate 是 app/ billing/ keys/ providers/ ratelimit/ routing/ streaming/ 七个
# 平级包；智能文档问答助手是 agent/ memory/ rag/ server/ 四个平级包；两者都没有
# src/。写死 src/ 会让这两类项目要么凭空多一个空目录，要么检查只扫空目录而
# 「绿」——那正是「比没有守卫更糟」的假绿。
#
# 探测顺序：
#   1. .harness.conf 里的 CODE_ROOTS=（安装时写定，稳定口径）
#   2. pyproject.toml 的 packages / where
#   3. 顶层含 __init__.py 的目录 + 顶层散落的 .py
# 探测不出就 FAIL，理由是「不知道查哪里」而不是「没有 src/」——前者可操作。
CODE_ROOTS=()
if [ -f .harness.conf ]; then
  # shellcheck disable=SC1091
  . ./.harness.conf
fi

if [ ${#CODE_ROOTS[@]} -eq 0 ]; then
  probe_roots() {
    local found=()
    if [ -f pyproject.toml ] && grep -q '^\[tool\.' pyproject.toml; then
      # setuptools/hatch 的 packages 或 src 布局声明
      while IFS= read -r line; do
        line=$(printf '%s' "$line" | tr -d ' ",' | sed 's/^.*=//' | xargs 2>/dev/null || true)
        [ -n "$line" ] && [ -d "$line" ] && found+=("$line")
      done < <(grep -E '^\s*(packages|where)\s*=' pyproject.toml 2>/dev/null || true)
    fi
    # 顶层包（含 __init__.py 的一级目录），排除常见非代码目录
    for d in */; do
      d="${d%/}"
      case "$d" in
        .*|node_modules|venv|.venv|build|dist|docs|tests|assets|data*) continue ;;
      esac
      [ -f "$d/__init__.py" ] && found+=("$d")
    done
    # 顶层散落的 .py（单文件项目）
    local toplevel_py
    toplevel_py=$(find . -maxdepth 1 -name '*.py' -not -name 'setup.py' 2>/dev/null | sed 's|^\./||' | tr '\n' ' ')
    for f in $toplevel_py; do found+=("$f"); done
    printf '%s\n' "${found[@]}" | awk 'NF' | sort -u
  }
  mapfile -t CODE_ROOTS < <(probe_roots)
fi

if [ ${#CODE_ROOTS[@]} -eq 0 ]; then
  echo "[check] ${MODE}: FAIL（找不到可检查的代码根）" >&2
  echo "  本项目的 .py 代码在哪？在仓库根建 .harness.conf 写：" >&2
  echo "      CODE_ROOTS=(你的包目录 另一个包目录)" >&2
  echo "  单文件项目写：CODE_ROOTS=(mains.py)" >&2
  exit 1
fi
echo "[check] 代码根: ${CODE_ROOTS[*]}"

trap 'rc=$?; echo "[check] ${MODE}: FAIL（退出码 ${rc}）" >&2; exit "$rc"' ERR

case "$MODE" in
  fast)
    # 1) 结构守卫：docstring 不许写成 f-string。不依赖任何项目约定，通用。
    echo "[check] 结构守卫：文档字符串不许写成 f-string"
    py scripts/check_docstring_shape.py "${CODE_ROOTS[@]}"

    # 2) lint：只查改动的 .py。查全仓会让历史告警一次性刷屏，查不到「这次改坏了什么」。
    if py -m ruff --version >/dev/null 2>&1; then
      files=$(changed_paths "${CODE_ROOTS[@]}" tests scripts | grep -E '\.py$' || true)
      if [ -n "$files" ]; then
        echo "[check] lint: ruff check（改动文件）"
        # shellcheck disable=SC2086 - 按行拆分是刻意的，路径不含空格是约定
        py -m ruff check $files
      else
        echo "[check] lint: 无改动的 .py，跳过"
      fi
    else
      echo "[check] lint: ruff 未安装，跳过（安装由你执行：uv add --dev ruff）"
    fi

    # 3) 类型：只在代码根有改动时跑。全量 mypy 在项目变大后会是秒级门的瓶颈，
    #    而只改文档时它不可能变红。
    files=$(changed_paths "${CODE_ROOTS[@]}" | grep -E '\.py$' || true)
    if [ -n "$files" ]; then
      if py -m mypy --version >/dev/null 2>&1; then
        echo "[check] types: mypy"
        py -m mypy
      else
        echo "[check] types: mypy 未安装，跳过（安装由你执行：uv add --dev mypy）"
      fi
    else
      echo "[check] types: 代码根无改动，跳过"
    fi

    # 4) 测试：FAST_TESTS 为空时明说「没有守卫」，不算通过。
    #    新项目一上来就没有专属守卫，这里必须可见，否则又是一处假绿。
    #    项目不用 pytest 时直接说明，不假装跑过——pytest 未安装就报红会
    #    拦住与本检查无关的提交。
    FAST_TESTS=()
    if [ ${#FAST_TESTS[@]} -eq 0 ]; then
      echo "[check] tests: 尚无结构守卫用例（FAST_TESTS 为空）——这是如实报告，不是通过"
    elif ! py -c "import pytest" >/dev/null 2>&1; then
      echo "[check] tests: pytest 未安装，跳过（安装由你执行：uv add --dev pytest）"
    else
      echo "[check] tests: ${#FAST_TESTS[@]} 个结构守卫文件"
      py -m pytest -q "${FAST_TESTS[@]}"
    fi
    ;;
  *)
    echo "用法: $0 [fast]" >&2
    printf '[check] %s: SKIP（无此档位）\n' "$MODE" >&2
    exit 2
    ;;
esac

trap - ERR
echo "[check] ${MODE}: PASS"
