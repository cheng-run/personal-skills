# 语法自检：PowerShell 解析不了的文件，钩子整条失效且是静默的。
# 2026-11-29 把 `["']` 塞进单引号字符串，PS 在第二个 `'` 处截断，
# 28 条用例全 ParserError —— 这类错误必须在跑用例之前就拦住。
#
# 只查 BOM，不查行尾：本仓库 .gitattributes 规定 `* text=auto eol=lf`，
# 而 PS 5.1 读 LF 文件没问题——2026-11-29 在 LF 工作树上跑 28 条用例全绿。
# 原先要求 CRLF 是我的过度设计，会与仓库规矩直接冲突。
#
# BOM 是必须的：缺了它 PS 5.1 按 ANSI 读，中文注释变乱码，
# 报 `# : The term '<BOM>#' is not recognized`，钩子静默失效。
param([string]$Path = "C:\Users\XOS\.claude\hooks\stop_gate.ps1")

if (-not (Test-Path -LiteralPath $Path)) {
    "[失败] 找不到文件: $Path"
    exit 1
}

$tokens = $null
$errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$tokens, [ref]$errors)

if ($errors -and $errors.Count -gt 0) {
    "[失败] $Path 解析出错，共 $($errors.Count) 处："
    $errors | Select-Object -First 5 | ForEach-Object {
        "  行 $($_.Extent.StartLineNumber): $($_.Message)"
        "    $($_.Extent.Text)"
    }
    exit 1
}

# BOM 必须恰好 1 个（双 BOM 同样让 PS 报 `# : The term '<BOM>#'`）
$bytes = [System.IO.File]::ReadAllBytes($Path)
$bomCount = 0
for ($i = 0; $i -lt $bytes.Length - 2; $i++) {
    if ($bytes[$i] -eq 0xEF -and $bytes[$i+1] -eq 0xBB -and $bytes[$i+2] -eq 0xBF) { $bomCount++ }
}

if ($bomCount -ne 1) {
    "[失败] BOM=$bomCount（须恰好 1）：缺了中文会乱码，多了同样报错"
    exit 1
}

$text = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
$crlf = ([regex]::Matches($text, "`r`n")).Count
"[通过] $Path 语法与 BOM 合规（$($tokens.Count) tokens，CRLF=$crlf）"
exit 0
