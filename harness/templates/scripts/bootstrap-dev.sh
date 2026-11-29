#!/usr/bin/env bash
# 把仓里的钩子装进 .git/hooks/。
#
# 为什么需要：.git/hooks/ 是每台机器自己的目录，不随 clone 走。钩子本体在
# scripts/hooks/ 里入库，这个脚本负责装回去。它不下载任何东西。
#
# 也可以改用 `git config core.hooksPath scripts/hooks` 免掉复制这一步，
# 但那仍是每台机器要设一次的本地配置，省的是「复制」不是「安装」。
set -euo pipefail

cd "$(dirname "$0")/.."

if [ ! -d scripts/hooks ]; then
  echo "[错误] 缺 scripts/hooks/，请确认 clone 完整。" >&2
  exit 1
fi

chmod +x scripts/check.sh scripts/bootstrap-dev.sh
mkdir -p .git/hooks
cp scripts/hooks/pre-commit .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit

echo "已安装 pre-commit 钩子。"
echo "提示：ruff / mypy 未入库；需要时由你执行：uv add --dev ruff mypy"
