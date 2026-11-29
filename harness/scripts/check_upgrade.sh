#!/usr/bin/env bash
# 扫描项目，报告它是否达到「该升级护栏」的条件。
#
# 用法：
#   check_upgrade.sh [项目根目录] [--force]
#
# 无参数默认扫当前目录；--force 强制打印每个信号的判定过程（便于手工验证
# 提醒逻辑真的会触发，而不是只在自然命中时才响）。
#
# 退出码：0 = 有信号（或有 --force）；1 = 无信号。
set -uo pipefail

TARGET="."
FORCE=0
for arg in "$@"; do
  case "$arg" in
    --force) FORCE=1 ;;
    *) TARGET="$arg" ;;
  esac
done

cd "$TARGET" 2>/dev/null || { echo "[错误] 目录不存在: $TARGET" >&2; exit 2; }
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || {
  echo "[跳过] $TARGET 不是 git 仓库，无法判定升级信号。"
  exit 1
}

HITS=0
report() {
  # $1 信号名  $2 是否命中(1/0)  $3 证据
  if [ "$2" -eq 1 ]; then
    HITS=$((HITS + 1))
    echo "[信号] $1 —— $3"
  elif [ "$FORCE" -eq 1 ]; then
    echo "[未命中] $1 —— $3"
  fi
}

# 1) 第二个提交者：本地钩子管不住别人，该上 CI
authors=$(git shortlog -sn --all 2>/dev/null | wc -l | tr -d ' ')
if [ "${authors:-0}" -gt 1 ]; then s=1; else s=0; fi
report "出现第二个提交者" "$s" "作者数=$authors（>1 时本地钩子管不住别人，该上 CI）"

# 2) 开始部署：有 Dockerfile / 部署配置 / release tag
deploy=0
evidence=""
for f in Dockerfile docker-compose.yml docker-compose.yaml; do
  if [ -f "$f" ]; then deploy=1; evidence="$evidence $f"; fi
done
tags=$(git tag --list 2>/dev/null | wc -l | tr -d ' ')
if [ "${tags:-0}" -gt 0 ]; then deploy=1; evidence="$evidence release-tag×$tags"; fi
report "开始部署" "$deploy" "证据:${evidence:- 无}"

# 3) 测试规模增长：秒级的 fast 档开始变慢，该分档
if [ -d tests ]; then
  count=$(find tests -name 'test_*.py' 2>/dev/null | wc -l | tr -d ' ')
  if [ "${count:-0}" -gt 10 ]; then s=1; else s=0; fi
  report "测试规模增长" "$s" "测试文件 $count 个（超过 10 个时分档通常已划算）"
else
  report "测试规模增长" 0 "无 tests/ 目录"
fi

echo
if [ "$HITS" -gt 0 ]; then
  echo "有 $HITS 项达到升级条件。想升的话告诉 coding agent，由它按需加档——本脚本只提醒，不改任何文件。"
  exit 0
fi
echo "无升级信号。"
exit 1
