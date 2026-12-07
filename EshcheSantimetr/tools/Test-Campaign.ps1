param(
    [Parameter(Mandatory)][string]$GodotPath,
    [ValidateSet(0,1,2,3)][int]$Level = 0,
    [ValidateRange(1,65532)][int]$BasePort = 18777,
    [switch]$VerboseEngine
)

$ErrorActionPreference = 'Stop'
$engine = (Resolve-Path -LiteralPath $GodotPath).Path
$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$logDir = Join-Path (Split-Path -Parent $project) 'test-results/campaign'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$levels = if ($Level -eq 0) { @(1, 2, 3) } else { @($Level) }
$failed = @()

foreach ($course in $levels) {
    $argsForGame = @('--headless', '--path', ('"{0}"' -f $project))
    if ($VerboseEngine) { $argsForGame += '--verbose' }
    $argsForGame += @('--script', 'res://tests/CampaignRun.gd', '--', '--low-graphics',
        '--level', $course, '--port', ($BasePort + $course))
    $processes = [System.Collections.Generic.List[System.Diagnostics.Process]]::new()
    try {
        foreach ($role in @('host', 'guest')) {
            $roleArgs = if ($role -eq 'host') { @('--host') } else { @('--join', '127.0.0.1') }
            $launch = @{
                FilePath = $engine
                ArgumentList = $argsForGame + $roleArgs
                PassThru = $true
                WindowStyle = 'Hidden'
                RedirectStandardOutput = (Join-Path $logDir ("{0}-{1}.log" -f $course, $role))
                RedirectStandardError = (Join-Path $logDir ("{0}-{1}.error.log" -f $course, $role))
            }
            $processes.Add((Start-Process @launch))
            if ($role -eq 'host') { Start-Sleep -Milliseconds 1000 }
        }

        $deadline = [DateTime]::UtcNow.AddSeconds(57)
        foreach ($process in $processes) {
            $remaining = [Math]::Max(0, [int]($deadline - [DateTime]::UtcNow).TotalMilliseconds)
            if (-not $process.WaitForExit($remaining) -or $process.ExitCode -ne 0) { $failed += $course }
        }
        foreach ($role in @('host', 'guest')) {
            $stdout = Join-Path $logDir ("{0}-{1}.log" -f $course, $role)
            $stderr = Join-Path $logDir ("{0}-{1}.error.log" -f $course, $role)
            $result = Get-Content -LiteralPath $stdout | Select-String -Pattern '^CAMPAIGN (PASS|FAIL)'
            $runtimeErrors = Select-String -LiteralPath @($stdout, $stderr) -Pattern '(^|\s)ERROR:' -Quiet
            Write-Output ("Level {0}, {1}. {2}" -f $course, $role, $result)
            if ($runtimeErrors -or -not ($result -match '^CAMPAIGN PASS')) { $failed += $course }
        }
    } finally {
        foreach ($process in $processes) {
            if (-not $process.HasExited) { $process.Kill() }
            $process.Dispose()
        }
    }
}

if ($failed.Count -gt 0) {
    $list = ($failed | Sort-Object -Unique) -join ', '
    throw "Campaign exercise failed on level(s) $list. Logs at $logDir"
}
Write-Output "Campaign exercises passed. Logs at $logDir"
