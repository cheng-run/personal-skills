# 把收工门装进 ~/.claude/hooks/，并核对编码。
#
# 为什么需要这个脚本而不是手工 copy：PS 5.1 把无 BOM 的 UTF-8 当 ANSI 读，
# 中文注释会变成乱码，报 `# : The term '<BOM>#' is not recognized`，
# 钩子于是整条失效（而且是静默的——Stop 钩子失败不拦任何东西）。
# 2026-11-29 实测：多写一个 BOM 就复现了这个错。
#
# 仓内 scripts/stop_gate.ps1 是唯一真源；本脚本只负责拷到安装点，
# 再按字节核对 BOM 个数与行尾，不一致就红。

param(
    [string]$Target = (Join-Path $env:USERPROFILE ".claude\hooks\stop_gate.ps1")
)

$ErrorActionPreference = 'Stop'

# $PSScriptRoot 只在 `-File` 调用下可靠；用 `& script.ps1` 调用时它是空的
# （2026-11-29 实测：报「找不到路径 ...\..\scripts\stop_gate.ps1」）。
# $MyInvocation.MyCommand.Path 两种调用方式都有值。
$here = $PSScriptRoot
if ([string]::IsNullOrEmpty($here)) { $here = Split-Path -Parent $MyInvocation.MyCommand.Path }

$src = Join-Path $here "scripts\stop_gate.ps1"
$src = (Resolve-Path -LiteralPath $src).Path

$dir = Split-Path -Parent $Target
if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }

Copy-Item -LiteralPath $src -Destination $Target -Force
"[写入] $Target"

$bytes = [System.IO.File]::ReadAllBytes($Target)
$bom = 0
for ($i = 0; $i -lt $bytes.Length - 2; $i++) {
    if ($bytes[$i] -eq 0xEF -and $bytes[$i+1] -eq 0xBB -and $bytes[$i+2] -eq 0xBF) { $bom++ }
}

$text = [System.IO.File]::ReadAllText($Target, [System.Text.Encoding]::UTF8)
$crlf = ([regex]::Matches($text, "`r`n")).Count
$lf   = ([regex]::Matches($text, "(?<!`r)`n")).Count

$ok = ($bom -eq 1) -and ($lf -eq 0)
"BOM 个数: $bom（必须 1）"
"CRLF: $crlf  裸 LF: $lf（必须 0）"

if (-not $ok) {
    "[失败] 编码不合规，钩子会被 PS 5.1 读成乱码而整条失效。"
    exit 1
}

# 顺带核对 settings.json 里有没有挂上这条钩子——装了但没挂，等于没装。
$settings = Join-Path $env:USERPROFILE ".claude\settings.json"
if (Test-Path -LiteralPath $settings) {
    $raw = [System.IO.File]::ReadAllText($settings, [System.Text.Encoding]::UTF8)
    $leaf = Split-Path -Leaf $Target
    if ($raw -match [regex]::Escape($leaf)) {
        "[核对] settings.json 已引用 $leaf"
    } else {
        "[提醒] settings.json 里没有 $leaf —— 脚本装好了，但没有挂进 hooks.Stop，不会触发。"
        "       加一条：{ `"type`": `"command`", `"command`": `"powershell`", `"args`": [`"-NoProfile`", `"`", `"-ExecutionPolicy`", `"`", `"Bypass`", `"`", `"-File`", `"`", `"$($Target -replace '\\','\\')`"], `"timeout`": 20 }"
    }
}

"[通过] 收工门已装到 $Target"
exit 0
