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
copy_unless_exists "$TEMPLATES/tests/conftest.py"                 tests/conftest.py
copy_unless_exists "$TEMPLATES/pytest.ini"                        pytest.ini
copy_unless_exists "$TEMPLATES/.gitignore"                        .gitignore

# AGENTS.md 单独处理：已有就绝不覆盖，它通常是人工写的。
if [ -f AGENTS.md ]; then
  echo "[跳过] AGENTS.md 已存在，未覆盖（模板在 harness/templates/AGENTS.md）"
else
  cp "$TEMPLATES/AGENTS.md" AGENTS.md
  echo "[写入] AGENTS.md"
fi

# 没有 src/ 时 check.sh 会直接红，先建出来免得第一次提交就被拦。
if [ ! -d src ]; then
  mkdir -p src
  echo "[写入] src/（空目录；check.sh 需要它，否则判据直接 FAIL）"
fi

chmod +x scripts/check.sh scripts/bootstrap-dev.sh 2>/dev/null || true
bash scripts/bootstrap-dev.sh

echo
echo "装完了。下一步："
echo "  1. 装依赖：uv add --dev ruff mypy pytest"
echo "  2. 拉一次基线检查：scripts/check.sh fast"
echo "  3. 按你的实际情况改写 AGENTS.md"
