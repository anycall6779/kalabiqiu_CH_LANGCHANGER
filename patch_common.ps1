$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Find-GameRootFromPath([string]$Path) {
    if (!$Path -or !(Test-Path -LiteralPath $Path -ErrorAction SilentlyContinue)) { return $null }
    $item = Get-Item -LiteralPath $Path -ErrorAction SilentlyContinue
    if (!$item) { return $null }
    $p = if ($item.PSIsContainer) { $item.FullName } else { $item.DirectoryName }
    for ($i=0; $i -lt 8 -and $p; $i++) {
        foreach ($relative in @('Version.txt','PM\Binaries\Win64\CalabiyauVideo\version')) {
            $v = Join-Path $p $relative
            if ((Test-Path -LiteralPath $v -PathType Leaf) -and (Test-Path -LiteralPath (Join-Path $p 'PM\Content') -PathType Container)) {
                try { if ((Get-Content -LiteralPath $v -Raw -ErrorAction Stop).Trim() -match '^\d+$') { return $p } } catch { }
            }
        }
        $p = Split-Path -Path $p -Parent
    }
    return $null
}
function Save-DetectedGameRoot([string]$Root) {
    try { [IO.File]::WriteAllText((Join-Path $PSScriptRoot 'game_path.txt'),$Root,[Text.Encoding]::UTF8) } catch { }
    Write-Host "Found game folder: $Root"
    return $Root
}
function Resolve-GameRoot([string]$ExplicitRoot, [switch]$NoPrompt) {
    if ($ExplicitRoot) {
        $found = Find-GameRootFromPath $ExplicitRoot
        if ($found) { return $found }
        return (Resolve-Path -LiteralPath $ExplicitRoot).Path
    }
    $found = Find-GameRootFromPath $PSScriptRoot
    if ($found) { return Save-DetectedGameRoot $found }
    $cache = Join-Path $PSScriptRoot 'game_path.txt'
    if (Test-Path -LiteralPath $cache) {
        $found = Find-GameRootFromPath ((Get-Content -LiteralPath $cache -Raw).Trim())
        if ($found) { return Save-DetectedGameRoot $found }
    }
    # Probe known library locations on every ready local disk; no full-disk scan.
    $drives = @([IO.DriveInfo]::GetDrives() | Where-Object { $_.IsReady -and $_.DriveType -in @('Fixed','Removable') })
    $libraries = @('WeGameApps','WeGameAppsLibrary','Games\WeGameApps','Games\WeGame','WeGame','Tencent\WeGameApps','Program Files\WeGameApps','Program Files (x86)\WeGameApps')
    foreach ($drive in $drives) {
        foreach ($library in $libraries) {
            $p = Join-Path $drive.RootDirectory.FullName "$library\rail_apps\Calabiyau(2001755)"
            $found = Find-GameRootFromPath $p
            if ($found) { return Save-DetectedGameRoot $found }
        }
    }
    foreach ($key in @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*')) {
        foreach ($app in @(Get-ItemProperty -Path $key -ErrorAction SilentlyContinue)) {
            $name = $app.PSObject.Properties['DisplayName']
            if (!$name -or $name.Value -notmatch 'Calabiyau|Strinova|WeGame|Tencent|2001755|卡拉彼丘') { continue }
            foreach ($field in @('InstallLocation','DisplayIcon')) {
                $value = $app.PSObject.Properties[$field]
                if (!$value -or !$value.Value) { continue }
                $candidate = ([string]$value.Value -replace ',\s*-?\d+$','').Trim('"')
                $found = Find-GameRootFromPath $candidate
                if ($found) { return Save-DetectedGameRoot $found }
            }
        }
    }
    try {
        foreach ($proc in @(Get-CimInstance Win32_Process -Filter "Name='Calabiyau-Win64-Shipping.exe' OR Name='Calabiyau.exe'" -ErrorAction Stop)) {
            $found = Find-GameRootFromPath $proc.ExecutablePath
            if ($found) { return Save-DetectedGameRoot $found }
        }
    } catch { }
    # A bounded scan only inside game-related top-level folders (four levels).
    $scanTimer = [Diagnostics.Stopwatch]::StartNew()
    foreach ($drive in $drives) {
        $queue = New-Object System.Collections.Queue
        foreach ($folder in @(Get-ChildItem -LiteralPath $drive.RootDirectory.FullName -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch '^(Windows|Users|ProgramData|\$Recycle.Bin|System Volume Information)$' -and !($_.Attributes -band [IO.FileAttributes]::ReparsePoint) })) {
            $queue.Enqueue(@($folder.FullName,0))
        }
        $visited=0
        while ($queue.Count -and $visited -lt 400 -and $scanTimer.Elapsed.TotalSeconds -lt 8) {
            $pair=$queue.Dequeue(); $visited++
            $found = Find-GameRootFromPath $pair[0]
            if ($found) { return Save-DetectedGameRoot $found }
            if ($pair[1] -ge 4) { continue }
            foreach ($child in @(Get-ChildItem -LiteralPath $pair[0] -Directory -ErrorAction SilentlyContinue | Where-Object { !($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -and $_.Name -notmatch '^(Content|Engine|Binaries|Saved|node_modules|\.git)$' })) {
                $queue.Enqueue(@($child.FullName,([int]$pair[1]+1)))
            }
        }
    }
    if ($NoPrompt) { throw 'Game folder was not found automatically.' }
    Add-Type -AssemblyName System.Windows.Forms
    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    $dialog.Description = '게임 폴더를 선택하세요. Version.txt 와 PM 폴더가 있는 위치입니다.'
    $dialog.ShowNewFolderButton=$false
    try {
        while ($dialog.ShowDialog() -eq [Windows.Forms.DialogResult]::OK) {
            $found = Find-GameRootFromPath $dialog.SelectedPath
            if ($found) { return Save-DetectedGameRoot $found }
            [Windows.Forms.MessageBox]::Show('게임 폴더가 아닙니다. Version.txt 와 PM 폴더가 있는 위치를 선택해 주세요.','한국어 패치') | Out-Null
        }
    } finally { $dialog.Dispose() }
    throw 'Game folder selection cancelled. No game files changed.'
}
function Get-Version([string]$Root) {
    foreach ($relative in @('Version.txt','PM\Binaries\Win64\CalabiyauVideo\version')) {
        $p = Join-Path $Root $relative
        if (Test-Path -LiteralPath $p) {
            $v = (Get-Content -LiteralPath $p -Raw).Trim()
            if ($v -match '^\d+(?:\.\d+)*$') { return $v }
        }
    }
    throw 'Game version could not be detected.'
}
function Assert-GameClosed {
    $running = @(Get-Process | Where-Object { $_.ProcessName -match '^(Calabiyau|Strinova|ACE)([-_].*)?$' })
    if ($running.Count) { throw 'Game or ACE is running. Close it first. No game process will be terminated automatically.' }
}
function Test-SameFileBytes([string]$First, [string]$Second) {
    # Used only to avoid removing a file changed by someone else.
    if (!(Test-Path -LiteralPath $First -PathType Leaf) -or !(Test-Path -LiteralPath $Second -PathType Leaf)) { return $false }
    if ((Get-Item -LiteralPath $First).Length -ne (Get-Item -LiteralPath $Second).Length) { return $false }
    return [Convert]::ToBase64String([IO.File]::ReadAllBytes($First)) -ceq [Convert]::ToBase64String([IO.File]::ReadAllBytes($Second))
}
function Get-ManagedPath([string]$Root, [string]$Name) {
    if (!$Name -or $Name -ne [IO.Path]::GetFileName($Name)) { throw 'Invalid managed backup file name.' }
    return Join-Path $Root $Name
}
