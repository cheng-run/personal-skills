# 语法自检：PowerShell 解析不了的文件，钩子整条失效且是静默的。
# 2026-11-29 把 `["']` 塞进单引号字符串，PS 在第二个 `'` 处截断，
# 28 条用例全 ParserError —— 这类错误必须在跑用例之前就拦住。
param([string]$Path = "C:\Users\XOS\.claude\hooks\stop_gate.ps1")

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

# 顺带核对编码：BOM 必须 1 个、不能有裸 LF
$bytes = [System.IO.File]::ReadAllBytes($Path)
$bomCount = 0
for ($i = 0; $i -lt $bytes.Length - 2; $i++) {
    if ($bytes[$i] -eq 0xEF -and $bytes[$i+1] -eq 0xBB -and $bytes[$i+2] -eq 0xBF) { $bomCount++ }
}
$text = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
$bareLf = ([regex]::Matches($text, "(?<!`r)`n")).Count

if ($bomCount -ne 1 -or $bareLf -ne 0) {
    "[失败] 编码不合规: BOM=$bomCount（须 1）  裸LF=$bareLf（须 0）"
    exit 1
}

"[通过] $Path 语法与编码均合规（$($tokens.Count) tokens）"
exit 0
