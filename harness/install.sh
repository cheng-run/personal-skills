#!/usr/bin/env bash
# 把最小护栏装进一个 Python 项目。幂等：重复跑不会覆盖已有文件。
#
# 用法：
#   install.sh <目标项目根目录>
#
# 只装「最小可用集」四件：钩子挂载点、check.sh、docstring 守卫、两个通用夹具。
# 变异检验、前端档、契约档一概不给——它们绑定具体项目，抄过去就是空壳。
set -euo pipefail

TEMPLATES="$(cd "$(dirname "$0")/templates" && pwd)"
TARGET="${1:-}"

if [ -z "$TARGET" ]; then
  echo "用法: $0 <目标项目根目录>" >&2
  exit 2
fi
if [ ! -d "$TARGET" ]; then
  echo "[错误] 目标目录不存在: $TARGET" >&2
  exit 2
fi
cd "$TARGET"

if [ ! -d .git ]; then
  echo "[错误] $TARGET 不是 git 仓库；先 git init。" >&2
  exit 2
fi

# 幂等：已存在就跳过并明说，不静默覆盖别人的改动。
copy_unless_exists() {
  local src="$1" dst="$2"
  mkdir -p "$(dirname "$dst")"
  if [ -e "$dst" ]; then
    echo "[跳过] $dst 已存在，未覆盖"
  else
    cp "$src" "$dst"
    echo "[写入] $dst"
  fi
}

copy_unless_exists "$TEMPLATES/scripts/check.sh"                  scripts/check.sh
copy_unless_exists "$TEMPLATES/scripts/check_docstring_shape.py"  scripts/check_docstring_shape.py
copy_unless_exists "$TEMPLATES/scripts/hooks/pre-commit"          scripts/hooks/pre-commit
copy_unless_exists "$TEMPLATES/scripts/bootstrap-dev.sh"          scripts/bootstrap-dev.sh
copy_unless_exists "$TEMPLATES/.gitignore"                        .gitignore

# pytest 那套（conftest.py + pytest.ini）只在项目确实用 pytest 时装。
#
# 为什么：不是每个 Python 项目都用 pytest。智能文档问答助手用的是自写的
# tests/run_golden.py 脚本，没有 pytest 依赖——2026-11-29 装上去时 conftest.py
# 直接 import pytest 会让本来就跑不了的环境更跑不了，而它原本什么都不缺。
# 判断依据：pyproject 里的 pytest 依赖/配置、requirements、或已有 pytest 配置文件。
uses_pytest() {
  if [ -f pytest.ini ] || [ -f tox.ini ] || [ -f setup.cfg ]; then return 0; fi
  if [ -f conftest.py ]; then return 0; fi
  if [ -f pyproject.toml ]; then
    grep -q '^\[tool\.pytest' pyproject.toml && return 0
    grep -qiE '"?(pytest|pytest-[a-z-]+)"?' pyproject.toml && return 0
  fi
  for req in requirements.txt requirements-dev.txt requirements-dev.in; do
    [ -f "$req" ] && grep -qi '^pytest' "$req" && return 0
  done
  return 1
}

if uses_pytest; then
  copy_unless_exists "$TEMPLATES/tests/conftest.py" tests/conftest.py
  # pytest.ini 只在项目完全没有 pytest 配置时写：它的优先级高于 pyproject.toml，
  # 多写一个会让原有 markers/testpaths 静默失效（2026-11-29 MiniMax 实测）。
  if [ -f pytest.ini ] || [ -f tox.ini ] || [ -f setup.cfg ] \
     || { [ -f pyproject.toml ] && grep -q '^\[tool\.pytest' pyproject.toml; }; then
    echo "[跳过] 已有 pytest 配置，未写 pytest.ini（若缺 allow_network marker，手动加进现有配置）"
  else
    copy_unless_exists "$TEMPLATES/pytest.ini" pytest.ini
  fi
else
  echo "[跳过] 本项目似乎不用 pytest（无 pytest 依赖/配置），不装 conftest.py 与 pytest.ini"
  echo "       若确实要用 pytest：先 uv add --dev pytest，再重跑本脚本。"
fi

# AGENTS.md 单独处理：已有就绝不覆盖，它通常是人工写的。
if [ -f AGENTS.md ]; then
  echo "[跳过] AGENTS.md 已存在，未覆盖（模板在 harness/templates/AGENTS.md）"
else
  cp "$TEMPLATES/AGENTS.md" AGENTS.md
  echo "[写入] AGENTS.md"
fi

# 探测代码根，写进 .harness.conf。
#
# 不假设 src/ ——src-layout 只是众多布局之一。实测反例：FlowGate 是 app/ billing/
# keys/ … 七个平级包，智能文档问答助手是 agent/ memory/ rag/ server/ 四个平级包，
# 两个项目都没有 src/。硬写 src/ 会让它们要么凭空多一个空目录，要么检查只扫
# 空目录而「绿」。
#
# 探测结果打印出来让人当场核对；写进文件后口径就固定了，不会因工作树或分支不同
# 而漂。探测不出就明说，由人来指定——红的提示可操作，绿的假象只会骗人。
probe_code_roots() {
  local found=()
  for d in */; do
    d="${d%/}"
    case "$d" in
      .*|node_modules|venv|.venv|build|dist|docs|tests|assets|data*) continue ;;
    esac
    [ -f "$d/__init__.py" ] && found+=("$d")
  done
  # 顶层散落的 .py（单文件或脚本式项目）
  while IFS= read -r f; do
    [ -n "$f" ] && found+=("${f#./}")
  done < <(find . -maxdepth 1 -name '*.py' -not -name 'setup.py' 2>/dev/null)
  printf '%s\n' "${found[@]}" 2>/dev/null | awk 'NF' | sort -u
}

if [ -f .harness.conf ]; then
  echo "[跳过] .harness.conf 已存在，未覆盖"
else
  mapfile -t ROOTS < <(probe_code_roots)
  if [ ${#ROOTS[@]} -eq 0 ]; then
    echo "[警告] 探测不到代码根。check.sh 会 FAIL 直到你在 .harness.conf 指定。"
    echo "       例：CODE_ROOTS=(mypkg another_pkg)"
    cat > .harness.conf <<'CONF'
# 检查哪些目录/文件。改这里即可，不用改 check.sh。
CODE_ROOTS=()
CONF
    echo "[写入] .harness.conf（空的，待你填）"
  else
    {
      echo "# 检查哪些目录/文件。安装时探测得到，可按实际修改。"
      echo "CODE_ROOTS=(${ROOTS[*]})"
    } > .harness.conf
    echo "[写入] .harness.conf → 代码根: ${ROOTS[*]}"
    echo "       以上是探测结果，不对就编辑这个文件。"
  fi
fi

chmod +x scripts/check.sh scripts/bootstrap-dev.sh 2>/dev/null || true
bash scripts/bootstrap-dev.sh

echo
echo "装完了。下一步："
echo "  1. 装依赖：uv add --dev ruff mypy pytest"
echo "  2. 拉一次基线检查：scripts/check.sh fast"
echo "  3. 核对 .harness.conf 的代码根是否正确"
echo "  4. 按你的实际情况改写 AGENTS.md"
