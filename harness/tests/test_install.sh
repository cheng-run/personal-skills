#!/usr/bin/env bash
# 回归测试：护栏必须真的会红。
#
# 为什么这文件存在：一个永远绿的守卫比没有守卫更糟——它让人以为有保护。
# 所以每条用例都是「扰动来源 → 断言它变红」，而不是「跑一遍看它绿」。
#
# 用法：bash tests/test_install.sh
set -uo pipefail

HARNESS="$(cd "$(dirname "$0")/.." && pwd)"
PASS=0
FAIL=0

ok()   { PASS=$((PASS + 1)); echo "[PASS] $1"; }
bad()  { FAIL=$((FAIL + 1)); echo "[FAIL] $1" >&2; }

# 建一个一次性的假项目：git 仓库 + main 分支（有初始提交，否则 main 尚未出生，
# 守卫会因「找不到 main」而红——那是守卫的正确行为，不是夹具想要的初始状态）。
new_project() {
  local d
  d=$(mktemp -d)
  git -C "$d" init -q -b main
  git -C "$d" config user.email t@example.com
  git -C "$d" config user.name t
  # 用 pytest 的项目（有依赖声明），安装时才会装 conftest.py / pytest.ini。
  cat > "$d/pyproject.toml" <<'TOML'
[project]
name = "x"
version = "0"
dependencies = ["pytest>=8"]
TOML
  # 先建包目录，安装时才能探测到代码根。
  mkdir -p "$d/mypkg"
  printf '"""占位。"""\n' > "$d/mypkg/__init__.py"
  bash "$HARNESS/install.sh" "$d" >/dev/null 2>&1
  git -C "$d" add -A
  git -C "$d" commit -q -m "chore: 初始提交"
  echo "$d"
}

# --- 用例 1：探测不到任何代码根时必须 FAIL，不能静默假绿 -------------------
# 注意：不是「没有 src/ 就 FAIL」——src/ 只是众多布局之一，这条规则本身曾是错的。
p=$(mktemp -d)
git -C "$p" init -q -b main
git -C "$p" config user.email t@example.com
git -C "$p" config user.name t
printf 'x\n' > "$p/readme.txt"
git -C "$p" add -A >/dev/null 2>&1
git -C "$p" commit -q -m init >/dev/null 2>&1
bash "$HARNESS/install.sh" "$p" >/dev/null 2>&1
out=$(cd "$p" && bash scripts/check.sh fast 2>&1)
rc=$?
if [ $rc -ne 0 ] && printf '%s' "$out" | grep -q "找不到可检查的代码根"; then
  ok "无代码根时 FAIL 并给出可操作的指引（rc=$rc）"
else
  bad "无代码根时应 FAIL，实际 rc=$rc"
fi
rm -rf "$p"

# --- 用例 1b：平铺多包布局（FlowGate 形态）必须全被探测到 ---------------
p=$(mktemp -d)
git -C "$p" init -q -b main
git -C "$p" config user.email t@example.com
git -C "$p" config user.name t
for pkg in app billing keys providers; do
  mkdir -p "$p/$pkg"
  printf '"""占位。"""\n' > "$p/$pkg/__init__.py"
done
git -C "$p" add -A >/dev/null 2>&1
git -C "$p" commit -q -m init >/dev/null 2>&1
bash "$HARNESS/install.sh" "$p" >/dev/null 2>&1
conf=$(cat "$p/.harness.conf" 2>/dev/null)
if printf '%s' "$conf" | grep -q "app" && printf '%s' "$conf" | grep -q "billing" \
   && printf '%s' "$conf" | grep -q "keys" && printf '%s' "$conf" | grep -q "providers"; then
  ok "平铺多包布局全部探测到"
else
  bad "平铺多包未全部探测到：$conf"
fi
rm -rf "$p"

# --- 用例 2：f-string docstring 必须被抓到 --------------------------------
p=$(new_project)
cat > "$p/mypkg/bad.py" <<'PY'
def f():
    f"""文档字符串写成了 f-string。"""
PY
git -C "$p" add -A >/dev/null 2>&1
git -C "$p" commit -q -m init >/dev/null 2>&1
cat > "$p/mypkg/bad.py" <<'PY'
def f():
    f"""文档字符串写成了 f-string。"""
PY
out=$(cd "$p" && bash scripts/check.sh fast 2>&1)
rc=$?
if [ $rc -ne 0 ] && printf '%s' "$out" | grep -q "f-string docstring"; then
  ok "f-string docstring 被守卫抓到"
else
  bad "f-string docstring 未被抓到（rc=$rc）"
fi
rm -rf "$p"

# --- 用例 3：正常的 docstring 必须放过（守卫要能绿） ---------------------
p=$(new_project)
cat > "$p/mypkg/good.py" <<'PY'
def f():
    """这是正常的文档字符串。"""
    return 1
PY
git -C "$p" add -A >/dev/null 2>&1
git -C "$p" commit -q -m init >/dev/null 2>&1
out=$(cd "$p" && bash scripts/check.sh fast 2>&1)
rc=$?
if [ $rc -eq 0 ] && printf '%s' "$out" | grep -q "\[check\] fast: PASS"; then
  ok "正常 docstring 通过（判据行出现）"
else
  bad "正常 docstring 未通过（rc=$rc）"
  printf '%s\n' "$out" | tail -5 >&2
fi
rm -rf "$p"

# --- 用例 4：判据行是最后一行 --------------------------------------------
p=$(new_project)
cat > "$p/mypkg/good.py" <<'PY'
"""模块文档。"""
PY
git -C "$p" add -A >/dev/null 2>&1
git -C "$p" commit -q -m init >/dev/null 2>&1
last=$(cd "$p" && bash scripts/check.sh fast 2>/dev/null | tail -1)
case "$last" in
  "[check] fast: PASS") ok "判据行在最后一行" ;;
  *) bad "最后一行不是判据行：$last" ;;
esac
rm -rf "$p"

# --- 用例 5：没有 main 分支时必须报错，不能静默退化 ----------------------
# 注意：必须先有一次提交。分支尚未出生（空仓库）时守卫刻意放行，否则会拦住
# 让 main 出生的那次提交——那是另一个用例覆盖的形态。
p=$(mktemp -d)
git -C "$p" init -q -b trunk
git -C "$p" config user.email t@example.com
git -C "$p" config user.name t
# 装护栏前先提交一次，避免钩子介入首次提交。
mkdir -p "$p/mypkg"; printf '"""占位。"""\n' > "$p/mypkg/__init__.py"
git -C "$p" add -A >/dev/null 2>&1
git -C "$p" commit -q -m init >/dev/null 2>&1
bash "$HARNESS/install.sh" "$p" >/dev/null 2>&1
out=$(cd "$p" && bash scripts/check.sh fast 2>&1)
rc=$?
if [ $rc -eq 2 ] && printf '%s' "$out" | grep -q "找不到 main"; then
  ok "无 main 分支时报错退出（rc=2）"
else
  bad "无 main 分支时应报错退出，实际 rc=$rc"
fi
rm -rf "$p"

# --- 用例 7：空仓库首次提交不能被钩子拦住（死锁回归） --------------------
p=$(mktemp -d)
git -C "$p" init -q -b main
git -C "$p" config user.email t@example.com
git -C "$p" config user.name t
bash "$HARNESS/install.sh" "$p" >/dev/null 2>&1
mkdir -p "$p/mypkg"
printf '"""占位。"""\n' > "$p/mypkg/__init__.py"
git -C "$p" add -A >/dev/null 2>&1
if git -C "$p" commit -q -m "chore: 首次提交" >/dev/null 2>&1; then
  ok "空仓库首次提交不被钩子拦住（无死锁）"
else
  bad "空仓库首次提交被钩子拦住——main 永远无法出生"
fi
rm -rf "$p"

# --- 用例 6：幂等——重复安装不覆盖已有文件 ------------------------------
p=$(new_project)
echo "# 我自己的改动" > "$p/mypkg/mine.py"
before=$(sha256sum "$p/mypkg/mine.py" | cut -d' ' -f1)
bash "$HARNESS/install.sh" "$p" >/dev/null 2>&1
after=$(sha256sum "$p/mypkg/mine.py" | cut -d' ' -f1)
if [ "$before" = "$after" ]; then
  ok "重复安装不覆盖已有文件"
else
  bad "重复安装覆盖了已有文件"
fi
rm -rf "$p"

# --- 用例 8：升级提醒必须能红能绿 ----------------------------------------
q=$(mktemp -d)
git -C "$q" init -q -b main
git -C "$q" config user.email a@example.com
git -C "$q" config user.name alice
printf 'x\n' > "$q/a.txt"
git -C "$q" add -A >/dev/null 2>&1
git -C "$q" commit -q -m init >/dev/null 2>&1
if bash "$HARNESS/scripts/check_upgrade.sh" "$q" >/dev/null 2>&1; then
  bad "单作者单项目不应报升级信号"
else
  ok "单作者单项目无信号（绿）"
fi
printf 'y\n' > "$q/b.txt"
git -C "$q" add -A >/dev/null 2>&1
git -C "$q" -c user.name=bob -c user.email=b@example.com commit -q -m second >/dev/null 2>&1
touch "$q/Dockerfile"
mkdir -p "$q/tests"
for i in $(seq 1 12); do printf 'def test_x():\n    pass\n' > "$q/tests/test_$i.py"; done
out=$(bash "$HARNESS/scripts/check_upgrade.sh" "$q" 2>&1)
rc=$?
if [ $rc -eq 0 ] && printf '%s' "$out" | grep -q "出现第二个提交者" \
   && printf '%s' "$out" | grep -q "开始部署" \
   && printf '%s' "$out" | grep -q "测试规模增长"; then
  ok "三个升级信号都触发（红）"
else
  bad "升级信号未全部触发（rc=$rc）"
fi
rm -rf "$q"

# --- 用例 9：项目已有 pyproject pytest 配置时，不许写 pytest.ini ----------
# pytest.ini 优先级高于 pyproject.toml，多写一个会让项目原有 markers/testpaths
# 全部失效。2026-11-29 在 MiniMax-H3-prompt 真实验收时踩到。
p=$(mktemp -d)
git -C "$p" init -q -b main
git -C "$p" config user.email t@example.com
git -C "$p" config user.name t
cat > "$p/pyproject.toml" <<'TOML'
[project]
name = "x"
version = "0"
[tool.pytest.ini_options]
testpaths = ["tests"]
markers = ["allow_network: x"]
TOML
mkdir -p "$p/mypkg"
printf '"""占位。"""\n' > "$p/mypkg/__init__.py"
git -C "$p" add -A >/dev/null 2>&1
git -C "$p" commit -q -m init >/dev/null 2>&1
bash "$HARNESS/install.sh" "$p" >/dev/null 2>&1
if [ -f "$p/pytest.ini" ]; then
  bad "已有 pyproject pytest 配置时仍写了 pytest.ini（会覆盖原配置）"
else
  ok "已有 pyproject pytest 配置时不写 pytest.ini"
fi
rm -rf "$p"

# --- 用例 10：项目完全没有 pytest 配置时，应当写 pytest.ini --------------
p=$(new_project)
if [ -f "$p/pytest.ini" ]; then
  ok "无 pytest 配置时正常写入 pytest.ini"
else
  bad "无 pytest 配置时应写 pytest.ini，实际没有"
fi
rm -rf "$p"

# --- 用例 11：项目不用 pytest 时，不许装 conftest.py / pytest.ini ----------
# 智能文档问答助手用自写的 tests/run_golden.py，没有 pytest 依赖。
# 装进去的 conftest.py 会 import pytest，让本来能跑的环境反而炸。
p=$(mktemp -d)
git -C "$p" init -q -b main
git -C "$p" config user.email t@example.com
git -C "$p" config user.name t
cat > "$p/pyproject.toml" <<'TOML'
[project]
name = "x"
version = "0"
dependencies = ["fastapi>=0.1"]
TOML
mkdir -p "$p/mypkg" "$p/tests"
printf '"""占位。"""\n' > "$p/mypkg/__init__.py"
printf '# 自写运行器\n' > "$p/tests/run_golden.py"
git -C "$p" add -A >/dev/null 2>&1
git -C "$p" commit -q -m init >/dev/null 2>&1
bash "$HARNESS/install.sh" "$p" >/dev/null 2>&1
if [ -f "$p/tests/conftest.py" ] || [ -f "$p/pytest.ini" ]; then
  bad "项目不用 pytest 却装了 conftest.py/pytest.ini"
else
  ok "项目不用 pytest 时不装 pytest 那套"
fi
rm -rf "$p"

echo
echo "==== 结果: PASS=$PASS FAIL=$FAIL ===="
[ $FAIL -eq 0 ] || exit 1
