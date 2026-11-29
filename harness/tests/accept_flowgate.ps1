# 真项目验收：用真实项目的形状造 transcript，看收工门在该项目上会不会误报/漏报。
#
# 为什么不用真实 transcript：FlowGate 在当前 cwd 下从没开过 Claude Code 会话
# （~/.claude/projects/d-----python-FlowGate/ 只有 memory/，0 份 .jsonl），
# 所以这里按它 pyproject.toml 里的真实配置造等价会话。脚本会把这一点打印出来，
# 不能把结果当成「已在该项目上真实跑过」。
#
# 用法：pwsh accept_flowgate.ps1 [-Hook <path>]
param([string]$Hook = "C:\Users\XOS\.claude\hooks\stop_gate.ps1")

$ErrorActionPreference = 'Stop'
$root = Join-Path $env:TEMP "sg_fg"
if (Test-Path $root) { Remove-Item -Recurse -Force $root }
New-Item -ItemType Directory -Path $root -Force | Out-Null

# 每会话只报一次 => 上一轮的标记会让这一轮的 WARN 用例静默。
# 不清理就会看到「判据坏了」的假象（2026-11-29 自己踩过一次）。
$stateDir = Join-Path $env:TEMP "claude-stop-gate"
if (Test-Path $stateDir) { Get-ChildItem -LiteralPath $stateDir -Filter 'fg-*.warned' | Remove-Item -Force }

$proj = "D:\项目\python\FlowGate"
$target = Join-Path $proj "app\main.py"

$script:seq = 0
# 一条命令产生两条记录，靠 id 配对；返回单个字符串，不往管道里丢杂音
# （第一版 Rec/Res 各自打印 JSON，@(...) 把它们当数组元素收了进去）。
function CommandPair {
    param([string]$Tool, [hashtable]$CallArgs, [string]$Out)
    $script:seq++
    $id = "call_$($script:seq)"
    $use = @{ type="assistant"; message=@{ role="assistant"; content=@(
        @{ type="tool_use"; id=$id; name=$Tool; input=$CallArgs }
    ) } } | ConvertTo-Json -Compress -Depth 8
    $res = @{ type="user"; message=@{ role="user"; content=@(
        @{ type="tool_result"; tool_use_id=$id; content="(omitted)" }
    ) }; toolUseResult=@{ stdout=$Out; stderr=""; interrupted=$false } } | ConvertTo-Json -Compress -Depth 8
    return ($use + "`n" + $res)
}

function EditOnly {
    param([string]$Path)
    $script:seq++
    @{ type="assistant"; message=@{ role="assistant"; content=@(
        @{ type="tool_use"; id="call_$($script:seq)"; name="Edit"
           input=@{ file_path=$Path; old_string="x"; new_string="y" } }
    ) } } | ConvertTo-Json -Compress -Depth 8
}

$pass = 0; $fail = 0
function Run {
    param([string]$Name, [string[]]$Lines, [string]$Expect)
    $p = Join-Path $root ($Name + ".jsonl")
    [System.IO.File]::WriteAllText($p, ($Lines -join "`n"), (New-Object System.Text.UTF8Encoding($false)))

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = (Get-Command powershell.exe).Source
    $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$Hook`""
    $psi.RedirectStandardInput = $true; $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true; $psi.UseShellExecute = $false
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
    $json = @{ transcript_path = $p; cwd = $proj; session_id = ("fg-" + $Name) } | ConvertTo-Json -Compress
    $pr = [System.Diagnostics.Process]::Start($psi)
    $pr.StandardInput.Write($json); $pr.StandardInput.Close()
    $out = $pr.StandardOutput.ReadToEnd(); $err = $pr.StandardError.ReadToEnd(); $pr.WaitForExit()

    $said = 'silent'; if (-not [string]::IsNullOrWhiteSpace($out)) { $said = 'WARN' }
    $ok = ($said -eq $Expect) -and ($pr.ExitCode -eq 0) -and [string]::IsNullOrWhiteSpace($err)
    if ($ok) { $script:pass++ } else { $script:fail++ }
    $tag = 'FAIL'; if ($ok) { $tag = 'PASS' }
    "{0}  {1,-24} want={2,-6} got={3,-6} rc={4}" -f $tag, $Name, $Expect, $said, $pr.ExitCode
    if ($err) { "      !stderr: $($err -replace '\s+',' ')" }
    if ($said -eq 'WARN') {
        $o = $out | ConvertFrom-Json
        ($o.systemMessage -split "`n" | Where-Object { $_ -match '改动|已搜' }) | ForEach-Object { "      | $_" }
    }
}

"Hook   : $Hook"
"Project: $proj  (无 check.sh；机械检查是 uv run pytest + ruff，见 pyproject.toml)"
"注意   : 本项目 cwd 下无历史会话，以下为按配置等价构造的 transcript"
""

Run "1-edit-nothing" @((EditOnly $target)) 'WARN'
Run "2-read-only" @(
    (EditOnly $target)
    (CommandPair 'Bash' @{ command='cat scripts/demo_w2.py'; description='看文件' } "print('x')")
) 'WARN'
Run "3-pytest-ran" @(
    (EditOnly $target)
    (CommandPair 'Bash' @{ command='uv run pytest -q'; description='跑测试' } "......`n5 passed in 2.31s")
) 'silent'
Run "4-pytest-red" @(
    (EditOnly $target)
    (CommandPair 'Bash' @{ command='uv run pytest -q'; description='跑测试' } "FAILED tests/test_auth_gate.py::test_x`n3 failed, 2 passed")
) 'silent'
Run "5-ruff" @(
    (EditOnly $target)
    (CommandPair 'Bash' @{ command='uv run ruff check app/'; description='lint' } "All checks passed!")
) 'silent'
Run "6-install-only" @(
    (EditOnly $target)
    (CommandPair 'Bash' @{ command='uv add --dev pytest ruff'; description='装依赖' } "Installed 12 packages")
) 'WARN'

""
"==== PASS=$pass FAIL=$fail ===="
if ($fail -gt 0) { exit 1 } else { exit 0 }
