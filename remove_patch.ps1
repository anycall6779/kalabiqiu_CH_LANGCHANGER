# 26SP5 restore-original / restore-original-absence workflow.
[CmdletBinding()]
param([string]$GameRoot = '')
. (Join-Path $PSScriptRoot 'patch_common.ps1')
$GameRoot = Resolve-GameRoot $GameRoot
$version = Get-Version $GameRoot
Assert-GameClosed
$managed = Join-Path $GameRoot "_ko_patch_work\backups\managed_26sp6_upload_$version"
$statePath = Join-Path $managed 'installation.json'
if (!(Test-Path -LiteralPath $statePath)) { throw 'Managed installation record not found; refusing to guess.' }
$state = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
if ($state.game_version -ne $version) { throw 'Backup record version mismatch.' }
$locres = Join-Path $GameRoot 'PM\Content\Localization\Game\zh-Hans\Game.locres'
$installedCopy = Get-ManagedPath $managed $state.installed_file
if (!(Test-SameFileBytes $locres $installedCopy)) { throw 'Current localization was changed outside this installer. It was not overwritten.' }
if ($state.original_present) {
    $previous = Get-ManagedPath $managed $state.previous_file
    if (!(Test-Path -LiteralPath $previous -PathType Leaf)) { throw 'Original backup missing.' }
    $tmp = "$locres.$PID.restore.tmp"
    try {
        Copy-Item -LiteralPath $previous -Destination $tmp -Force
        Assert-GameClosed
        Move-Item -LiteralPath $tmp -Destination $locres -Force
    } finally {
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp }
    }
} else {
    $recovery = Join-Path $managed ("Game.locres.removed_" + [guid]::NewGuid().ToString('N'))
    Assert-GameClosed
    Move-Item -LiteralPath $locres -Destination $recovery
}
$archive = Join-Path $managed ("installation.restored_" + [guid]::NewGuid().ToString('N') + '.json')
Move-Item -LiteralPath $statePath -Destination $archive
Write-Host "Restored pre-patch localization state for version $version. Backup files retained."
