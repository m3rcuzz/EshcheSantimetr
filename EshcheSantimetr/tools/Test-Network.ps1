[CmdletBinding(DefaultParameterSetName='Source')]
param(
    [Parameter(Mandatory, ParameterSetName='Source')][string]$GodotPath,
    [Parameter(Mandatory, ParameterSetName='Export')][string]$GamePath,
    [ValidateRange(1,65535)][int]$Port = 17777
)

$ErrorActionPreference = 'Stop'
$fromSource = $PSCmdlet.ParameterSetName -eq 'Source'
$executable = if ($fromSource) { $GodotPath } else { $GamePath }
$engine = (Resolve-Path -LiteralPath $executable).Path
$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$logSubdir = if ($fromSource) { 'test-results/network' } else { 'test-results/windows-network' }
$logDir = Join-Path (Split-Path -Parent $project) $logSubdir
New-Item -ItemType Directory -Force -Path $logDir | Out-Null

$common = @('--headless')
if ($fromSource) { $common += @('--path', ('"{0}"' -f $project)) }
$processes = [System.Collections.Generic.List[System.Diagnostics.Process]]::new()
try {
    foreach ($role in @('host', 'client')) {
        $roleArgs = if ($role -eq 'host') { @('--host') } else { @('--join', '127.0.0.1') }
        $engineLog = Join-Path $logDir ("{0}.engine.log" -f $role)
        $logArgs = if ($fromSource) { @() } else { @('--log-file', ('"{0}"' -f $engineLog)) }
        $argsForGame = $common + $logArgs + @('--') + $roleArgs + @('--port', $Port, '--test-mode', '--qa', $role)
        $launch = @{
            FilePath = $engine
            ArgumentList = $argsForGame
            PassThru = $true
            WindowStyle = 'Hidden'
            RedirectStandardOutput = (Join-Path $logDir ("{0}.log" -f $role))
            RedirectStandardError = (Join-Path $logDir ("{0}.error.log" -f $role))
        }
        $processes.Add((Start-Process @launch))
        if ($role -eq 'host') {
            Start-Sleep -Milliseconds 700
        }
    }

    $finished = $true
    foreach ($process in $processes) {
        $finished = $process.WaitForExit(70000) -and $finished
    }
    foreach ($role in @('host', 'client')) {
        Get-Content -LiteralPath (Join-Path $logDir ("{0}.log" -f $role))
        Get-Content -LiteralPath (Join-Path $logDir ("{0}.error.log" -f $role))
        if (-not $fromSource) {
            Get-Content -LiteralPath (Join-Path $logDir ("{0}.engine.log" -f $role))
        }
    }
    $runtimeErrors = Get-ChildItem -LiteralPath $logDir -Filter '*.log' |
        Select-String -Pattern 'SCRIPT ERROR:|(^|\s)ERROR:'
    if (-not $finished -or $runtimeErrors -or ($processes | Where-Object { $_.ExitCode -ne 0 })) {
        throw "Network exercise failed. Logs: $logDir"
    }
    Write-Output "Both network processes passed. Logs: $logDir"
} finally {
    foreach ($process in $processes) {
        if (-not $process.HasExited) { $process.Kill() }
        $process.Dispose()
    }
}
