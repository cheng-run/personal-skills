# 变异验证：把守卫逐个拆掉，确认回归用例真的会翻红。
#
# 绿的前提不是「用例写对了」，而是「守卫坏了用例会叫」。一个永远绿的门
# 和没有门一样——2026-11-29 本门开发中就踩过三次假绿（子 shell 里的 exit、
# 缺 set -e、读源码被当成跑检查），每次都是用例逼出来的。
#
# 每条变异只改一份**副本**，绝不动仓内原件；跑完即弃。

param(
    [string]$Hook  = (Join-Path $PSScriptRoot "..\scripts\stop_gate.ps1"),
    [string]$Suite = (Join-Path $PSScriptRoot "test_stop_gate.ps1")
)



$mutant = Join-Path $env:TEMP "sg_mutant.ps1"
$text   = [System.IO.File]::ReadAllText($Hook)

$mutations = @(
    @{ Name = "A) 判据恒真：checkRan 一开局就是 true"
       From = '$checkRan = $false'
       To   = '$checkRan = $true' }
    @{ Name = "B) 代码判定失效：codeEdits 永远为空"
       From = 'if ($codeEdits.Count -eq 0) { exit 0 }'
       To   = 'exit 0' }
    @{ Name = "C) 不配对输出：[check] 出现即算跑过"
       From = '        if ($cmd -and $cmd -match $displayCmd) { continue }'
       To   = '        $checkRan = $true; break' }
    @{ Name = "D) 展示命令不排除：读源码也算跑过"
       From = "if (`$cmd -match 'check\.(sh|ps1|py)' -and `$cmd -notmatch `$displayCmd) { `$checkRan = `$true }"
       To   = "if (`$cmd -match 'check\.(sh|ps1|py)') { `$checkRan = `$true }" }
    @{ Name = "E) 非代码文件也算改动：后缀判定失效"
       From = "if (`$p -notmatch '\.(py|ts|tsx|js|jsx|go|rs|java|kt|rb|php|cs|cpp|c|h|sh|ps1)`$') { return `$false }"
       To   = '# disabled' }
    @{ Name = "F) 每会话只报一次失效：标记不再生效"
       From = 'if (Test-Path -LiteralPath $marker) { exit 0 }'
       To   = '# disabled' }
)

$bad = 0
foreach ($m in $mutations) {
    if (-not $text.Contains($m.From)) {
        "SKIP  $($m.Name)  (anchor not found -- 判据改过，变异一并更新)"
        $bad++
        continue
    }
    [System.IO.File]::WriteAllText($mutant, $text.Replace($m.From, $m.To), (New-Object System.Text.UTF8Encoding($true)))

    $out = & $Suite -Hook $mutant 2>&1
    $summary = ($out | Select-String -Pattern '==== PASS=') -join ''
    if ($summary -match 'FAIL=0') {
        "FAIL  $($m.Name)  -> 用例仍全绿，说明这些用例测不出该守卫"
        $bad++
    } else {
        "PASS  $($m.Name)  -> $summary"
    }
}

""
if ($bad -gt 0) { "变异验证未通过：$bad 项"; exit 1 } else { "变异验证全部通过：每个守卫被拆除时用例都会翻红"; exit 0 }
