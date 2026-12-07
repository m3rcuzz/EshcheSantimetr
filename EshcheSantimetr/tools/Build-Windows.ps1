param([Parameter(Mandatory)][string]$GodotPath)

$ErrorActionPreference = 'Stop'
$engine = (Resolve-Path -LiteralPath $GodotPath).Path
$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$repo = Split-Path -Parent $project
$name = 'EshcheSantimetr-Windows-x64'
$builds = Join-Path $repo 'builds'
$release = Join-Path $builds $name
New-Item -ItemType Directory -Force -Path $release | Out-Null
$exePath = Join-Path $release 'EshcheSantimetr.exe'
$pckPath = Join-Path $release 'EshcheSantimetr.pck'

& $engine --headless --path $project --editor --import --quit
if ($LASTEXITCODE -ne 0) { throw 'Godot project import failed.' }
& $engine --headless --path $project --export-release 'Windows Desktop' $exePath
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $exePath) -or -not (Test-Path -LiteralPath $pckPath)) {
    throw 'Godot Windows export failed. Check the installed Godot export template.'
}

$launchers = Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'windows') -Filter 'Start*.bat' -File
if ($launchers.Count -ne 4) { throw 'The Windows package requires four launch scripts.' }
$launchers | Copy-Item -Destination $release
Copy-Item -LiteralPath (Join-Path $project 'docs/PLAY.md') -Destination $release
Copy-Item -LiteralPath (Join-Path $project 'docs/GODOT_COPYRIGHT.txt') -Destination $release
Compress-Archive -LiteralPath $release -DestinationPath (Join-Path $builds "$name.zip") -Force
Get-Item -LiteralPath $exePath, $pckPath, (Join-Path $builds "$name.zip")
