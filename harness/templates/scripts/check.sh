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
set -uo pipefail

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

# 没有 src/ 就直接失败，不静默跳过。
#
# 为什么：docstring 守卫、lint、mypy 都以 src/ 为输入，src/ 不存在时三段全部
# 跳过，check.sh fast 就成了永远绿色的空壳——一个永远绿的守卫比没有守卫更糟，
# 它让人以为有保护。宁可红着让人来改，也不要安静地假绿。
if [ ! -d src ]; then
  echo "[check] ${MODE}: FAIL（没有 src/ 目录，守卫无输入）" >&2
  echo "  先建 src/，或暂时卸掉 .git/hooks/pre-commit。" >&2
  exit 1
fi

trap 'rc=$?; echo "[check] ${MODE}: FAIL（退出码 ${rc}）" >&2; exit "$rc"' ERR

case "$MODE" in
  fast)
    # 1) 结构守卫：docstring 不许写成 f-string。不依赖任何项目约定，通用。
    echo "[check] 结构守卫：文档字符串不许写成 f-string"
    py scripts/check_docstring_shape.py src

    # 2) lint：只查改动的 .py。查全仓会让历史告警一次性刷屏，查不到「这次改坏了什么」。
    if py -m ruff --version >/dev/null 2>&1; then
      files=$(changed_paths src tests scripts | grep -E '\.py$' || true)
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

    # 3) 类型：只在 src/ 有改动时跑。全量 mypy 在项目变大后会是秒级门的瓶颈，
    #    而只改文档时它不可能变红。
    files=$(changed_paths src | grep -E '\.py$' || true)
    if [ -n "$files" ]; then
      if py -m mypy --version >/dev/null 2>&1; then
        echo "[check] types: mypy"
        py -m mypy
      else
        echo "[check] types: mypy 未安装，跳过（安装由你执行：uv add --dev mypy）"
      fi
    else
      echo "[check] types: src/ 无改动，跳过"
    fi

    # 4) 测试：FAST_TESTS 为空时明说「没有守卫」，不算通过。
    #    新项目一上来就没有专属守卫，这里必须可见，否则又是一处假绿。
    FAST_TESTS=()
    if [ ${#FAST_TESTS[@]} -eq 0 ]; then
      echo "[check] tests: 尚无结构守卫用例（FAST_TESTS 为空）——这是如实报告，不是通过"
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
