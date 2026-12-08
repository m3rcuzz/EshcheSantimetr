param(
    [Parameter(Mandatory)][string]$GodotPath,
    [string]$FFmpegPath,
    [ValidatePattern('^[0-9][0-9A-Za-z._-]*$')][string]$Version = '0.2.0',
    [ValidateSet(0, 1, 2, 3)][int[]]$Levels = @(0, 1, 2, 3),
    [ValidateRange(1, 65532)][int]$BasePort = 24777,
    [ValidateRange(0, 3)][int]$Quality = 1,
    [switch]$Measure,
    [switch]$KeepFrames
)

$ErrorActionPreference = 'Stop'
$engine = (Resolve-Path -LiteralPath $GodotPath).Path
$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$workspace = Split-Path -Parent $project
$mode = if ($Measure) { 'measure' } else { 'capture' }
$run = 'art-{0}-{1}-{2}' -f $Version, $mode, (Get-Date -Format 'yyyyMMdd-HHmmss')
$logDir = Join-Path $workspace "test-results/$run"
$levelsToRun = @($Levels | Sort-Object -Unique)
$invariant = [Globalization.CultureInfo]::InvariantCulture

if (-not $Measure) {
    $encoder = if ($FFmpegPath) { (Resolve-Path -LiteralPath $FFmpegPath).Path }
        else { (Get-Command 'ffmpeg.exe' -ErrorAction Stop).Source }
    $shotDir = Join-Path $workspace "screenshots/$run"
    $videoDir = Join-Path $workspace "videos/$run"
    New-Item -ItemType Directory -Path $shotDir, $videoDir | Out-Null
}
New-Item -ItemType Directory -Path $logDir | Out-Null

$takes = [System.Collections.Generic.List[object]]::new()
foreach ($level in $levelsToRun) {
    $takeDir = Join-Path $logDir "frames-$level"
    if (-not $Measure) { New-Item -ItemType Directory -Path $takeDir | Out-Null }
    $visibleRole = if ($Measure -or $level % 2 -eq 0) { 'host' } else { 'guest' }
    $port = [string]($BasePort + $level)
    $processes = [System.Collections.Generic.List[object]]::new()
    try {
        foreach ($role in @('host', 'guest')) {
            $stdout = Join-Path $logDir "$level-$role.log"
            $stderr = Join-Path $logDir "$level-$role.error.log"
            $engineFlags = @('--path', ('"{0}"' -f $project), '--audio-driver', 'Dummy',
                '--log-file', ('"{0}"' -f (Join-Path $logDir "$level-$role.engine.log")),
                '--script', 'res://tests/ArtReplay.gd')
            if ($role -ne $visibleRole) { $engineFlags += '--headless' }
            $inputFlags = @('--level', [string]$level, '--port', $port, '--replay-quality', [string]$Quality)
            $inputFlags += if ($role -eq 'host') { @('--host') } else { @('--join', '127.0.0.1') }
            if ($role -eq $visibleRole) {
                if ($Measure) { $inputFlags += '--measure' }
                else { $inputFlags += @('--replay-frames', ('"{0}"' -f $takeDir)) }
            }
            $launch = @{
                FilePath = $engine
                WorkingDirectory = $project
                WindowStyle = 'Hidden'
                ArgumentList = $engineFlags + @('--') + $inputFlags
                PassThru = $true
                RedirectStandardOutput = $stdout
                RedirectStandardError = $stderr
            }
            $job = Start-Process @launch
            $processes.Add(@{ Process = $job; Role = $role; Log = $stdout; ErrorLog = $stderr })
            if ($role -eq 'host') { Start-Sleep -Milliseconds 750 }
        }

        $deadline = [DateTime]::UtcNow.AddSeconds(57)
        foreach ($entry in $processes) {
            $job = $entry.Process
            while (-not $job.WaitForExit(350)) {
                if ([DateTime]::UtcNow -gt $deadline) { throw "Level $level $($entry.Role) timed out. Logs at $logDir" }
            }
            $success = Select-String -LiteralPath $entry.Log -Pattern '^CAMPAIGN PASS' -Quiet
            $runtimeErrors = Select-String -LiteralPath @($entry.Log, $entry.ErrorLog) -Pattern '(^|\s)ERROR:' -Quiet
            if ($job.ExitCode -ne 0 -or -not $success -or $runtimeErrors) {
                throw "Level $level $($entry.Role) failed with exit $($job.ExitCode). Logs at $logDir"
            }
            Get-Content -LiteralPath $entry.Log | Select-String '^CAMPAIGN PASS' | ForEach-Object { Write-Output $_.Line }
        }
    } finally {
        foreach ($entry in $processes) {
            $job = $entry.Process
            if (-not $job.HasExited) { $job.Kill() }
            $job.Dispose()
        }
    }

    $visibleLog = Join-Path $logDir "$level-$visibleRole.log"
    if ($Measure) {
        $metric = Select-String -LiteralPath $visibleLog -Pattern '^ART MEASURE '
        if (-not $metric) { throw "No graphics timing for level $level. See $visibleLog" }
        Write-Output $metric.Line
        Add-Content -LiteralPath (Join-Path $logDir 'metrics.txt') -Value $metric.Line -Encoding utf8
        continue
    }

    $metadata = Select-String -LiteralPath $visibleLog -Pattern '^ART FRAMES count=(\d+) seconds=([0-9.]+)$'
    if (-not $metadata) { throw "No capture metadata for level $level. See $visibleLog" }
    $count = [int]$metadata.Matches[0].Groups[1].Value
    $seconds = [double]::Parse($metadata.Matches[0].Groups[2].Value, $invariant)
    $takes.Add(@{ Level = $level; Folder = $takeDir; Count = $count; Seconds = $seconds })
}

if ($Measure) {
    Write-Output "Frame timing and ENet logs saved to $logDir"
    return
}

$total = ($takes | ForEach-Object { $_.Seconds } | Measure-Object -Sum).Sum
$target = $total
if ($levelsToRun.Count -eq 4) {
    if ($total -gt 89.5) { $target = 84.0 }
    if ($total -lt 60.5) { $target = 61.0 }
}
$pacing = ($target / $total).ToString('0.000000', $invariant)
$labels = @('warehouse', 'apartment', 'attic', 'cat')
$playlist = [System.Collections.Generic.List[string]]::new()
foreach ($take in $takes) {
    $rate = (($take.Count - 1) / $take.Seconds).ToString('0.000000', $invariant)
    $label = $labels[$take.Level]
    $clip = "take-$($take.Level).mp4"
    $pattern = Join-Path $take.Folder 'frame_%06d.jpg'
    $filter = "setpts=$pacing*PTS,fps=20,scale=1280:720:force_original_aspect_ratio=decrease:force_divisible_by=2,pad=1280:720:(ow-iw)/2:(oh-ih)/2,setsar=1,format=yuv420p"
    $encodeArgs = @('-nostdin', '-hide_banner', '-loglevel', 'error', '-n', '-framerate', $rate, '-start_number', 1,
        '-i', $pattern, '-vf', $filter, '-threads', 2, '-c:v', 'libx264', '-preset', 'veryfast', '-crf', 19,
        '-an', (Join-Path $logDir $clip))
    & $encoder @encodeArgs
    if ($LASTEXITCODE -ne 0) { throw "FFmpeg failed encoding $label" }
    $playlist.Add("file '$clip'")

    $slide = 0
    foreach ($fraction in @(0.045, 0.30, 0.58, 0.86)) {
        $slide++
        $frameNumber = 1 + [int][Math]::Floor(($take.Count - 1) * $fraction)
        $source = Join-Path $take.Folder ('frame_{0:000000}.jpg' -f $frameNumber)
        $shot = Join-Path $shotDir ('{0}-{1}.jpg' -f $label, $slide)
        Copy-Item -LiteralPath $source -Destination $shot
    }
}

$listPath = Join-Path $logDir 'playlist.txt'
$playlist | Set-Content -LiteralPath $listPath -Encoding ascii
$video = Join-Path $videoDir "EshcheSantimetr-Gameplay-v$Version.mp4"
$joinArgs = @('-nostdin', '-hide_banner', '-loglevel', 'error', '-n', '-f', 'concat', '-safe', 1, '-i', $listPath,
    '-c', 'copy', '-an', '-movflags', '+faststart', $video)
& $encoder @joinArgs
if ($LASTEXITCODE -ne 0) { throw 'FFmpeg failed joining the campaign footage' }

if (-not $KeepFrames) {
    $logRoot = (Resolve-Path -LiteralPath $logDir).Path + [IO.Path]::DirectorySeparatorChar
    foreach ($take in $takes) {
        $resolvedFrames = (Resolve-Path -LiteralPath $take.Folder).Path
        if (-not $resolvedFrames.StartsWith($logRoot, [StringComparison]::OrdinalIgnoreCase)) {
            throw "Refusing to remove a frame directory outside $logDir"
        }
        Remove-Item -LiteralPath $resolvedFrames -Recurse
    }
}
$summary = @("Gameplay: $video", "Screenshots: $shotDir", "Logs: $logDir",
    "Original duration: $($total.ToString('0.00', $invariant)) s", "Edit target: $($target.ToString('0.00', $invariant)) s")
$summary | Set-Content -LiteralPath (Join-Path $logDir 'capture.txt') -Encoding utf8
$summary | Write-Output
