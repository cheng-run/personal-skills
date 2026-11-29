# 收工门（Stop gate）：agent 宣布完成前，检查它到底跑没跑过检查。
#
# 与「提交门」的分工（三者别混）：
#   提交门  pre-commit → scripts/check.sh fast，提交前必须绿
#   收工门  本脚本，Stop 钩子，只提醒不拦
#   验收门  用户亲自跑真实流程后才合 main，见全局 AGENTS.md
#
# 判据（2026-11-29 定）：本会话改过代码、但全程没出现过任何检查输出 → 提醒一次。
# 为什么不硬拦：一个逻辑任务一次提交，完成态已被提交门兜住；裸露的只有
# 「跨多轮改了一半就宣布做完」这类中间切片，硬拦会误伤。
#
# 为什么读 transcript 而不是问模型：「我跑过检查了」是无证据断言
# （全局 AGENTS.md「结论的证据强度」）。transcript 是本会话的原始流水。
#
# 2026-11-29 实测 transcript 结构，每一条都是踩过的坑：
#   ① 改动证据：Write/Edit 的 tool_use.input.file_path 是干净来源。
#      file-history-snapshot.trackedFileBackups 虽带键，但记录重复且键不带
#      仓库根，拿去判「是不是代码」比 file_path 更脏。
#   ② 检查证据必须**配对**：tool_use 与 tool_result 是两条独立记录，靠
#      tool_use.id ↔ tool_result.tool_use_id 关联。不配对只扫全文件会踩一个
#      致命假绿——读过 check.sh 源码的会话，输出里带着字面量
#      `[check] ${MODE}: PASS`，于是「一次没跑过」被当成「跑过了」，门永不响。
#   ③ 命令名里含 check.sh 不等于跑过它：`cat scripts/check.sh`、
#      `Get-Content scripts/check.sh` 都含。展示类命令必须先排除。
#   ④ 会话范围不能用 cwd 卡：用户会跨仓库干活。改用「路径含 src/tests/scripts
#      段，或文件在某个 git 仓库内且是代码后缀」判代码；.archify/ 草稿、
#      memory/*.md、~/.claude 配置这些非代码改动自然被排除。
#   ⑤ 每会话只报一次：Stop 每轮都会触发，不限次就每轮弹一遍；噪音的下场是
#      被整个关掉，那还不如没有。
#   ⑥ 「检查」不止 check.sh：2026-11-29 在 FlowGate 验收时发现，只认 check.sh
#      会让一个用 `uv run pytest` 的项目**每会话必报**——它有完整的
#      [tool.pytest.ini_options] 与 ruff 依赖，就是没有 check.sh。判据因此扩成
#      两边任一成立：命令本身是检查命令，或输出带检查收尾行（N passed/N failed/
#      All checks passed）。反向也要防：`uv add --dev pytest`、`pip install ruff`
#      只是装工具，命令里含 pytest/ruff 但没跑，不能算检查过。
#
# 全程静默失败 exit 0：收工门是提醒，不能因为它自己出错而打断收工。
$ErrorActionPreference = 'SilentlyContinue'

# 输出端强制 UTF-8：宿主是 PowerShell 5.1，重定向 stdout 默认 OEM(GBK)，
# 按 UTF-8 解读会出乱码（2026-10-07 /evolve 实测过同一形态）。
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$inputJson = [Console]::In.ReadToEnd()
if ([string]::IsNullOrWhiteSpace($inputJson)) { exit 0 }

$h = $null
try { $h = $inputJson | ConvertFrom-Json } catch { exit 0 }
if ($null -eq $h) { exit 0 }

$tp = $h.transcript_path
if ([string]::IsNullOrEmpty($tp)) { exit 0 }
if (-not (Test-Path -LiteralPath $tp)) { exit 0 }

# Stop 在助手写完最后一条记录后触发；留一个短窗口让落盘完成
Start-Sleep -Milliseconds 250

# 一次全量读入：配对需要先有 id→命令 的映射，再回看输出
$raw = [System.IO.File]::ReadAllText($tp, [System.Text.Encoding]::UTF8)
$records = @()
foreach ($line in ($raw -split "`r?`n")) {
    if ([string]::IsNullOrWhiteSpace($line)) { continue }
    $d = $null
    try { $d = $line | ConvertFrom-Json } catch { continue }
    if ($null -ne $d) { $records += $d }
}

$calls    = @{}   # tool_use id -> @{ name; cmd }
$edits    = New-Object System.Collections.Generic.List[string]
$cmdCount = 0
$checkRan = $false

# 纯展示命令：读/搜一个文件不会「跑」它。
$displayCmd = '^\s*(cat|bat|less|more|head|tail|sed|awk|grep|rg|findstr|Get-Content|Select-String|type|open|echo|printf|Write-Output|Write-Host)\b'

# 装工具 ≠ 跑检查。FlowGate 用 `uv add --dev pytest ruff` 装依赖，命令里同样
# 出现 pytest/ruff 字样；2026-11-29 验收时靠这条排除掉它们，否则「装完就收工」
# 会被判成「查过了」。
$installCmd = '(?i)\b(uv\s+(add|pip\s+install|sync)|pip3?\s+install|pipx\s+install|npm\s+(i|install|add)|pnpm\s+(i|install|add)|yarn\s+add|cargo\s+add|go\s+get|poetry\s+add|conda\s+install)\b'

# 检查命令清单。这是唯一需要随工具更迭维护的地方，刻意写成一处，
# 加新工具只改这一行——不要散落到各个判据里。
# 只匹配「真的在跑」：行首或 &&/; 之后，或跟在子命令位置（uv run pytest）。
$checkCmd = '(?i)(?:^|[^\w.-])\s*(?:[\w./\\:-]*(?:uv|poetry|pdm|hatch)\s+run\s+)?(?:python[0-9.]*\s+-m\s+)?(?:pytest|py\.test|ruff|mypy|pyright|tox|nox|go\s+test|cargo\s+(?:test|check|clippy)|npm\s+(?:run\s+)?test|pnpm\s+(?:run\s+)?test|yarn\s+(?:run\s+)?test|make\s+(?:test|check|lint)|pre-commit\s+run|check\.sh|check\.ps1|check\.py)\b'

foreach ($d in $records) {
    $msg = $d.message
    if ($null -eq $msg) { continue }
    $content = $msg.content
    if ($content -isnot [System.Array]) { continue }

    foreach ($b in $content) {
        if ($null -eq $b) { continue }
        if ([string]$b.type -ne 'tool_use') { continue }
        $name = [string]$b.name
        $id   = [string]$b.id
        if ($name -in @('Write', 'Edit', 'NotebookEdit', 'MultiEdit')) {
            if ($b.input -and $b.input.file_path) {
                $edits.Add([string]$b.input.file_path)
                if ($id) { $calls[$id] = @{ name = $name; cmd = '' } }
            }
        } elseif ($name -in @('Bash', 'PowerShell')) {
            if ($b.input -and $b.input.command) {
                $cmd = [string]$b.input.command
                $cmdCount++
                if ($id) { $calls[$id] = @{ name = $name; cmd = $cmd } }
                if ($cmd -notmatch $displayCmd -and $cmd -notmatch $installCmd -and $cmd -match $checkCmd) {
                    $checkRan = $true
                }
            }
        }
    }
}

if ($edits.Count -eq 0) { exit 0 }

# 检查证据之二：某条非展示命令的输出里带 [check] 判据行。
# 判据行由 check.sh 自己打印（`[check] ${MODE}: PASS`），出现即说明真的跑过，
# 无论成败——本门只问「查没查过」，不问「查的结论」。
if (-not $checkRan) {
    # 输出侧的判据：检查工具自己打的收尾行。两处口径要能对上——
    # pytest 的 `5 passed in 2.31s` / `3 failed, 2 passed`、pytest-asyncio 的
    # `===== 5 passed =====`、ruff/mypy 的 `All checks passed!` / `Found N errors`、
    # go test 的 `ok  \tpkg\t0.01s` / `FAIL\tpkg`、cargo 的 `test result: ok.`。
    # 不用裸 `passed` 匹配：正文里讲「N passed」的散文太多，会误判。
    $checkOut = '(?im)(?:^|\s)\d+ (?:passed|failed|error|errors)\b|^=+ .*\b\d+ (passed|failed)\b|All checks passed|Found \d+ error|^ok\s+\S+|^FAIL\s+\S+|test result: (ok|FAILED)'

    foreach ($d in $records) {
        $res = $d.toolUseResult
        if ($null -eq $res) { continue }

        $out = $null
        if ($res -is [string]) { $out = $res }
        elseif ($res.stdout) { $out = [string]$res.stdout }
        if (-not $out) { continue }

        # 先看 [check] 判据行，再看各工具的收尾行
        if (-not ($out.Contains('[check]') -or $out -match $checkOut)) { continue }

        $cmd = ''
        $msg = $d.message
        if ($null -ne $msg -and $msg.content -is [System.Array]) {
            foreach ($b in $msg.content) {
                if ($null -eq $b) { continue }
                if ([string]$b.type -eq 'tool_result' -and $b.tool_use_id) {
                    $call = $calls[[string]$b.tool_use_id]
                    if ($null -ne $call) { $cmd = $call.cmd }
                }
            }
        }
        # 展示类命令的输出不算（`grep passed run.log` 也会带 N passed）；
        # 装工具的输出不算（pip 的收尾行里有 "Successfully installed" 之类）。
        if ($cmd -and ($cmd -match $displayCmd -or $cmd -match $installCmd)) { continue }
        $checkRan = $true
        break
    }
}

if ($checkRan) { exit 0 }

# 判定「改的是代码」：路径含 src/tests/scripts 段，或在 git 仓库内且是代码后缀。
# 两条缺一不可：只看后缀会把 README.md/AGENTS.md 算进来，只看目录段又会漏掉
# 仓库根的单文件脚本。
$isRepoDir = @{}
function Test-InRepo {
    param($dir)
    if ([string]::IsNullOrEmpty($dir)) { return $false }
    if ($isRepoDir.ContainsKey($dir)) { return $isRepoDir[$dir] }
    $hit = (Test-Path -LiteralPath (Join-Path $dir '.git'))
    $isRepoDir[$dir] = $hit
    return $hit
}

$codeEdits = @(
    $edits | Where-Object {
        $p = ($_ -replace '/', '\')
        if ($p -match '\\\.archify\\|\\\.git\\|\\node_modules\\|\\\.venv\\|\\venv\\') { return $false }
        if ($p -match '\\src\\|\\tests\\|\\scripts\\|\\test\\') { return $true }
        if ($p -notmatch '\.(py|ts|tsx|js|jsx|go|rs|java|kt|rb|php|cs|cpp|c|h|sh|ps1)$') { return $false }
        # 从文件所在目录往上找 .git，最多 6 层（仓库根可能比文件高好几级）
        $dir = Split-Path -Parent $p
        for ($i = 0; $i -lt 6; $i++) {
            if ([string]::IsNullOrEmpty($dir)) { return $false }
            if (Test-InRepo $dir) { return $true }
            $parent = Split-Path -Parent $dir
            if ($parent -eq $dir) { return $false }
            $dir = $parent
        }
        return $false
    } | Sort-Object -Unique
)

if ($codeEdits.Count -eq 0) { exit 0 }

# 每会话只提醒一次；标记按 session_id 落盘，用户看到后自己决定要不要跑。
$sessionId = [string]$h.session_id
if ($sessionId) {
    $stateDir = Join-Path $env:TEMP "claude-stop-gate"
    $marker   = Join-Path $stateDir ($sessionId + ".warned")
    if (Test-Path -LiteralPath $marker) { exit 0 }
    New-Item -ItemType Directory -Path $stateDir -Force | Out-Null
    Set-Content -LiteralPath $marker -Value (Get-Date -Format o) -Encoding UTF8
}

$preview = if ($codeEdits.Count -gt 4) {
    ($codeEdits[0..3] -join '；') + " 等 $($codeEdits.Count) 个文件"
} else {
    $codeEdits -join '；'
}

$msg = @"
[收工门] 本会话改过代码，但全程没有出现过任何检查输出。

  改动：$preview
  已搜：$cmdCount 条命令，没有一条跑过检查（check.sh / pytest / ruff / mypy 等），
        也没有哪条命令的输出带检查收尾行。

  这是提醒，不拦你。改动还没完就继续；已经完工就在收工前跑一次：
      scripts/check.sh fast        # 或本项目自己的检查命令（uv run pytest / ruff / mypy …）
  项目没有检查脚本时，如实说「本项目尚无守卫」比不提更好。
"@.Trim()

# 用 ConvertTo-Json 转义，避免中文引号/换行把 JSON 弄坏
$out = @{ systemMessage = $msg } | ConvertTo-Json -Compress
Write-Output $out
exit 0
