# Regression tests for stop_gate.ps1.  ASCII only on purpose:
# PS 5.1 reads UTF-8 files without BOM as ANSI, so non-ASCII would mojibake here.
#
# Each case builds a synthetic transcript, runs the real hook, and asserts
# whether it stays silent or emits a warning. A hook that only ever exits 0
# is decorative -- these cases are what prove it can go red.
#
# IMPORTANT: the hook reads [Console]::In, so it must run in a real child
# process. In-process `& hook.ps1` shares the host's stdin and the hook sees
# empty input -- it then "passes" every case by exiting 0. That false green
# was caught by case 1 on 2026-11-29 and is why invoke_hook.ps1 exists.

# Default to the copy that lives next to this file, so the repo is self-contained.
param([string]$Hook = (Join-Path $PSScriptRoot "..\scripts\stop_gate.ps1"))



$root = Join-Path $env:TEMP "sg_test"
if (Test-Path -LiteralPath $root) { Remove-Item -Recurse -Force $root }
New-Item -ItemType Directory -Path $root -Force | Out-Null

$invoker = Join-Path $PSScriptRoot "invoke_hook.ps1"

# A fake repo so the "is this code?" check has something to find
$repo = Join-Path $root "repo"
New-Item -ItemType Directory -Path (Join-Path $repo ".git") -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $repo "scripts") -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $repo "app") -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $root ".archify\explainer") -Force | Out-Null

$scriptFile = Join-Path $repo "scripts\check.sh"
$mdInRepo   = Join-Path $repo "README.md"
$pyInRepo   = Join-Path $repo "app\config.py"
$draftFile  = Join-Path $root ".archify\explainer\probe.md"
foreach ($f in @($scriptFile, $mdInRepo, $pyInRepo, $draftFile)) {
    New-Item -ItemType File -Path $f -Force | Out-Null
}

$pass = 0; $fail = 0
$script:cs = 0

# Clear any "already warned" markers from earlier runs, else the once-per-session
# guard makes every warning case silently pass on a second run of this suite.
$stateDir = Join-Path $env:TEMP "claude-stop-gate"
if (Test-Path -LiteralPath $stateDir) { Remove-Item -Recurse -Force $stateDir }

function Check {
    param([string]$Name, [string]$Transcript, [bool]$ExpectWarn, [string]$Session = "")
    # Each case gets its own session id: the hook warns once per session, so a
    # shared id would make every case after the first see the ".warned" marker.
    if (-not $Session) { $script:cs++; $Session = "case$($script:cs)" }
    $r = & $invoker -Hook $Hook -Transcript $Transcript -Cwd $root -SessionId $Session | ConvertFrom-Json
    $warned = $false
    $msg = ""
    if (-not [string]::IsNullOrWhiteSpace($r.Stdout)) {
        try {
            $o = $r.Stdout | ConvertFrom-Json
            if ($o.systemMessage) { $warned = $true; $msg = [string]$o.systemMessage }
        } catch { $warned = $true; $msg = "UNPARSEABLE: " + $r.Stdout }
    }
    if (-not [string]::IsNullOrWhiteSpace($r.Stderr)) { $script:fail++; "FAIL  $Name -- stderr: $($r.Stderr)"; return }

    # rc 0 + valid JSON whenever it speaks: a warning that also throws is not a warning
    $ok = ($r.ExitCode -eq 0) -and ($warned -eq $ExpectWarn)
    if ($ok) { $script:pass++ } else { $script:fail++ }
    $tag  = if ($ok) { "PASS" } else { "FAIL" }
    $want = if ($ExpectWarn) { "warn" } else { "silent" }
    $got  = if ($warned) { "warn" } else { "silent" }
    "{0}  {1,-50} want={2,-6} got={3,-6} rc={4}" -f $tag, $Name, $want, $got, $r.ExitCode
    if ($msg) { ($msg -split "`n" | Select-Object -First 2) | ForEach-Object { "        | $($_ -replace '\s+$','')" } }
}

function Invoke-Raw {
    param([string]$Json)
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName  = (Get-Command powershell.exe).Source
    $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$Hook`""
    $psi.RedirectStandardInput  = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError  = $true
    $psi.UseShellExecute = $false
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $p = [System.Diagnostics.Process]::Start($psi)
    $p.StandardInput.Write($Json)
    $p.StandardInput.Close()
    $out = $p.StandardOutput.ReadToEnd()
    $p.WaitForExit()
    return [pscustomobject]@{ Stdout = $out; ExitCode = $p.ExitCode }
}

function NewTranscript {
    param([string]$Name, [string[]]$Lines)
    $p = Join-Path $root $Name
    # $Lines must already be flat strings: a nested array stringifies with spaces
    # instead of newlines and puts two JSON records on one line.
    [System.IO.File]::WriteAllText($p, ($Lines -join "`n"), (New-Object System.Text.UTF8Encoding($false)))
    return $p
}

$script:seq = 0

function EditLine {
    param([string]$Path)
    $script:seq++
    @{ type = "assistant"; message = @{ role = "assistant"; content = @(
        @{ type = "tool_use"; id = "call_e$($script:seq)"; name = "Edit"
           input = @{ file_path = $Path; old_string = "a"; new_string = "b" } }
    ) } } | ConvertTo-Json -Compress -Depth 8
}

# ONE string holding two newline-separated records: the command's tool_use with
# an id, then the tool_result that references it. The hook pairs on that id,
# so a synthetic case without it would exercise the wrong code path.
function ToolPair {
    param([string]$Cmd, [string]$Out, [string]$Tool = "Bash")
    $script:seq++
    $id = "call_c$($script:seq)"
    $use = @{ type = "assistant"; message = @{ role = "assistant"; content = @(
        @{ type = "tool_use"; id = $id; name = $Tool; input = @{ command = $Cmd; description = "x" } }
    ) } } | ConvertTo-Json -Compress -Depth 8
    $res = @{ type = "user"; message = @{ role = "user"; content = @(
        @{ type = "tool_result"; tool_use_id = $id; content = "(omitted)" }
    ) }; toolUseResult = @{ stdout = $Out; stderr = ""; interrupted = $false } } | ConvertTo-Json -Compress -Depth 8
    return ($use + "`n" + $res)
}

# --- cases ---------------------------------------------------------------
$p = NewTranscript "1-no-check.jsonl" @((EditLine $scriptFile))
Check "1) edited code, no check at all" $p $true

$p = NewTranscript "2-check-output.jsonl" @(
    (EditLine $scriptFile)
    (ToolPair 'bash scripts/check.sh fast' "[check] code roots: app`n[check] fast: PASS")
)
Check "2) verdict line from a real command" $p $false

$p = NewTranscript "3-check-cmd-truncated.jsonl" @(
    (EditLine $scriptFile)
    (ToolPair 'bash "D:/w/scripts/check.sh" fast' "")
)
Check "3) check.sh ran, output truncated" $p $false

$p = NewTranscript "4-doc-only.jsonl" @((EditLine $draftFile))
Check "4) only .md draft, outside any repo" $p $false

$p = NewTranscript "5-md-in-repo.jsonl" @((EditLine $mdInRepo))
Check "5) README.md inside a repo" $p $false

$p = NewTranscript "6-py-in-repo.jsonl" @((EditLine $pyInRepo))
Check "6) app/config.py in repo, no check" $p $true

$p = NewTranscript "7-empty.jsonl" @()
Check "7) empty transcript" $p $false

$bad = Join-Path $root "8-malformed.jsonl"
$lines = @("{not json", "null", (EditLine $pyInRepo), "[1,2,3]")
[System.IO.File]::WriteAllText($bad, ($lines -join "`n"), (New-Object System.Text.UTF8Encoding($false)))
Check "8) malformed lines around a real edit" $bad $true

# 9: THE important one. The session only READ check.sh, so [check] shows up in
#    the output as file content -- that is not "ran a check" and must still warn.
$p = NewTranscript "9-print-source.jsonl" @(
    (EditLine $pyInRepo)
    (ToolPair 'Get-Content scripts/check.sh' 'echo "[check] ${MODE}: PASS"' 'PowerShell')
)
Check "9) [check] only from printing source" $p $true

# 10: same, via cat
$p = NewTranscript "10-cat-source.jsonl" @(
    (EditLine $pyInRepo)
    (ToolPair 'cat scripts/check.sh' 'echo "[check] ${MODE}: PASS"')
)
Check "10) [check] only from cat of source" $p $true

# 11: grep over source while also running a real check -> the real run counts
$p = NewTranscript "11-real-run-after-grep.jsonl" @(
    (EditLine $pyInRepo)
    (ToolPair 'grep -n check scripts/check.sh' '184:echo "[check] ${MODE}: PASS"')
    (ToolPair 'bash scripts/check.sh fast' "[check] fast: PASS")
)
Check "11) real run alongside a grep" $p $false

# 12: PowerShell-tool command produces the verdict line
$p = NewTranscript "12-pwsh-check.jsonl" @(
    (EditLine $pyInRepo)
    (ToolPair 'pwsh scripts\check.ps1 fast' "[check] fast: PASS" 'PowerShell')
)
Check "12) verdict line from PowerShell tool" $p $false

# 13: edited code under a repo's non-scripts dir, still no check -> warn
$deep = Join-Path $repo "app\sub\mod.py"
New-Item -ItemType Directory -Path (Split-Path -Parent $deep) -Force | Out-Null
New-Item -ItemType File -Path $deep -Force | Out-Null
$p = NewTranscript "13-deep-py.jsonl" @((EditLine $deep))
Check "13) nested .py inside repo, no check" $p $true

# 14: ~/.claude config file edited (not code) -> silent
$cfg = "C:\Users\XOS\.claude\settings.json"
$p = NewTranscript "14-claude-cfg.jsonl" @((EditLine $cfg))
Check "14) global settings.json edit" $p $false

# ---- FlowGate-shaped cases (2026-11-29 acceptance) ----------------------
# FlowGate has no check.sh at all: its mechanical check is `uv run pytest` plus
# ruff, declared in pyproject.toml. Before the criteria were widened, EVERY
# FlowGate session warned -- a gate that always fires is a gate people disable.

# 14a: ran uv run pytest -> silent
$p = NewTranscript "14a-pytest.jsonl" @(
    (EditLine $pyInRepo)
    (ToolPair 'uv run pytest -q' "......`n5 passed in 2.31s")
)
Check "14a) uv run pytest counts as a check" $p $false

# 14b: pytest all red -> still silent (the gate asks "did you check", not "did it pass")
$p = NewTranscript "14b-pytest-red.jsonl" @(
    (EditLine $pyInRepo)
    (ToolPair 'uv run pytest -q' "FAILED tests/test_auth_gate.py::test_x`n3 failed, 2 passed")
)
Check "14b) failing pytest still counts" $p $false

# 14c: ruff -> silent
$p = NewTranscript "14c-ruff.jsonl" @(
    (EditLine $pyInRepo)
    (ToolPair 'uv run ruff check app/' "All checks passed!")
)
Check "14c) ruff counts as a check" $p $false

# 14d: mypy -> silent
$p = NewTranscript "14d-mypy.jsonl" @(
    (EditLine $pyInRepo)
    (ToolPair 'uv run mypy app' "Success: no issues found in 3 source files")
)
Check "14d) mypy counts as a check" $p $false

# 14e: REVERSE. Installing the tools is not running them -- `uv add --dev pytest`
#      mentions pytest in the command but checked nothing.
$p = NewTranscript "14e-install-only.jsonl" @(
    (EditLine $pyInRepo)
    (ToolPair 'uv add --dev pytest ruff' "Resolved 12 packages`nInstalled 12 packages")
)
Check "14e) installing pytest/ruff is not a check" $p $true

# 14f: same, pip flavoured
$p = NewTranscript "14f-pip-install.jsonl" @(
    (EditLine $pyInRepo)
    (ToolPair 'pip install pytest ruff' "Successfully installed pytest-8.3.0 ruff-0.9.0")
)
Check "14f) pip install is not a check" $p $true

# 14g: prose alone is not a check -- an echo that merely contains "5 passed"
$p = NewTranscript "14g-echo-prose.jsonl" @(
    (EditLine $pyInRepo)
    (ToolPair 'echo "上次 5 passed"' "上次 5 passed")
)
Check "14g) echo of prose is not a check" $p $true

$r = Invoke-Raw (@{ transcript_path = (Join-Path $root "nope.jsonl"); cwd = $root } | ConvertTo-Json -Compress)
if ($r.ExitCode -eq 0 -and [string]::IsNullOrWhiteSpace($r.Stdout)) { $pass++; "PASS  15) missing transcript file" }
else { $fail++; "FAIL  15) missing transcript file rc=$($r.ExitCode)" }

$r = Invoke-Raw (@{ cwd = $root } | ConvertTo-Json -Compress)
if ($r.ExitCode -eq 0 -and [string]::IsNullOrWhiteSpace($r.Stdout)) { $pass++; "PASS  16) no transcript_path key" }
else { $fail++; "FAIL  16) no transcript_path key rc=$($r.ExitCode)" }

$r = Invoke-Raw ""
if ($r.ExitCode -eq 0 -and [string]::IsNullOrWhiteSpace($r.Stdout)) { $pass++; "PASS  17) empty stdin" }
else { $fail++; "FAIL  17) empty stdin rc=$($r.ExitCode)" }

$r = Invoke-Raw "{broken"
if ($r.ExitCode -eq 0 -and [string]::IsNullOrWhiteSpace($r.Stdout)) { $pass++; "PASS  18) unparseable stdin" }
else { $fail++; "FAIL  18) unparseable stdin rc=$($r.ExitCode)" }

# 19: same session, second Stop -> silent (once per session, else the gate
#     becomes noise and gets switched off)
$p = NewTranscript "19-once.jsonl" @((EditLine $pyInRepo))
Check "19) first Stop in a session" $p $true "once-session"
Check "19) second Stop, same session" $p $false "once-session"
Check "19) other session still warns" $p $true "once-session-2"

""
"==== PASS=$pass FAIL=$fail ===="
if ($fail -gt 0) { exit 1 } else { exit 0 }
