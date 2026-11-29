param([string]$Hook, [string]$Transcript, [string]$Cwd, [string]$SessionId = "test")

# Runs a hook the way Claude Code does: a real child process, JSON piped on stdin.
# In-process `& script.ps1` shares the host's stdin, so [Console]::In gets nothing
# and a hook reading stdin silently sees empty input -- it then "passes" every
# test by exiting 0. That false green was caught on 2026-11-29 and is why every
# test in this directory goes through this invoker.

$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName  = (Get-Command powershell.exe).Source
$psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$Hook`""
$psi.RedirectStandardInput  = $true
$psi.RedirectStandardOutput = $true
$psi.RedirectStandardError  = $true
$psi.UseShellExecute = $false
$psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
$psi.StandardErrorEncoding  = [System.Text.Encoding]::UTF8

$json = @{ transcript_path = $Transcript; cwd = $Cwd; session_id = $SessionId } | ConvertTo-Json -Compress

$p = [System.Diagnostics.Process]::Start($psi)
$p.StandardInput.Write($json)
$p.StandardInput.Close()
$out = $p.StandardOutput.ReadToEnd()
$err = $p.StandardError.ReadToEnd()
$p.WaitForExit()

[pscustomobject]@{ Stdout = $out; Stderr = $err; ExitCode = $p.ExitCode } | ConvertTo-Json -Compress
