# 26SP5 layout and loose-localization installation workflow.
[CmdletBinding()]
param([string]$GameRoot = '', [switch]$CheckOnly)
. (Join-Path $PSScriptRoot 'patch_common.ps1')
$GameRoot = Resolve-GameRoot $GameRoot -NoPrompt:$CheckOnly
$version = Get-Version $GameRoot
$catalog = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'patch_catalog.json') -Raw | ConvertFrom-Json
$entries = @($catalog.entries | Where-Object { $_.china_version -eq $version })
if ($entries.Count -ne 1) { throw "No prepared localization for version $version. Refusing a different version." }
$entry = $entries[0]
$payload = Join-Path $PSScriptRoot ($entry.payload -replace '/', '\')
if (!(Test-Path -LiteralPath $payload -PathType Leaf)) { throw "Payload missing: $payload" }
if ((Get-Item -LiteralPath $payload).Length -eq 0) { throw 'Payload is empty.' }
if ($CheckOnly) { Write-Host "Prepared payload found for exact version $version. No files changed."; return }
Assert-GameClosed
$locres = Join-Path $GameRoot 'PM\Content\Localization\Game\zh-Hans\Game.locres'
$managed = Join-Path $GameRoot "_ko_patch_work\backups\managed_26sp6_upload_$version"
$statePath = Join-Path $managed 'installation.json'
New-Item -ItemType Directory -Path $managed -Force | Out-Null
if (Test-Path -LiteralPath $statePath) {
    $state = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
    if ($state.game_version -ne $version) { throw 'Backup record belongs to another game version.' }
    if ($state.original_present -and !(Test-Path -LiteralPath (Get-ManagedPath $managed $state.previous_file))) { throw 'Original backup is missing; refusing to overwrite it.' }
} else {
    $id = [guid]::NewGuid().ToString('N')
    $present = Test-Path -LiteralPath $locres -PathType Leaf
    $previousName = "Game.locres.previous_$id"
    if ($present) { Copy-Item -LiteralPath $locres -Destination (Get-ManagedPath $managed $previousName) }
    $state = [pscustomobject]@{game_version=$version;original_present=[bool]$present;previous_file=$previousName;installed_file="Game.locres.installed_$id";installed_at=''}
}
$state.installed_at = Get-Date -Format o
$state | ConvertTo-Json | Set-Content -LiteralPath $statePath -Encoding UTF8
New-Item -ItemType Directory -Path (Split-Path -Path $locres -Parent) -Force | Out-Null
$tmp = "$locres.$PID.tmp"
try {
    Copy-Item -LiteralPath $payload -Destination $tmp -Force
    Assert-GameClosed
    Move-Item -LiteralPath $tmp -Destination $locres -Force
    Copy-Item -LiteralPath $payload -Destination (Get-ManagedPath $managed $state.installed_file) -Force
} finally {
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp }
}
Write-Host "Installed Korean localization for version $version"
Write-Host "Original backup preserved at: $managed"
