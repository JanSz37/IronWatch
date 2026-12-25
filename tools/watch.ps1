# Usage: watch.ps1 install <prg> <name> | logs <folder> <name> | backup <folder> <name> | activities <folder> <name> <file,file>
# Talks to the watch over USB (MTP). Only touches files of the app named <name> on the watch.
param([string]$mode, [string]$path, [string]$name, [string]$wanted)
$ErrorActionPreference = 'Stop'
if (!$name) { throw 'Missing app name.' }
$pattern = [regex]::Escape($name)
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$shell = New-Object -ComObject Shell.Application
function Child($folder, $name) { $folder.Items() | Where-Object { $_.Name -ieq $name } | Select-Object -First 1 }
# Explorer may hide extensions, so files are matched by base name.
function AppFiles($folder) { $folder.Items() | Where-Object { !$_.IsFolder -and $_.Name -match "^$pattern(\.|$)" } }
function WaitFor($what, $test) {
    for ($i = 0; $i -lt 60; $i++) { if (& $test) { return }; Start-Sleep -Milliseconds 500 }
    throw "Timeout: $what"
}
$watch = $shell.NameSpace(17).Items() | Where-Object { $_.Name -match 'fenix 7X Pro' } | Select-Object -First 1
if (!$watch) { throw 'Watch not found. Connect it by USB and unlock it.' }
# Opened again on every use, because a folder object can keep an old file list.
function Garmin() { (Child ($watch.GetFolder.Items() | Select-Object -First 1).GetFolder 'GARMIN').GetFolder }
function Apps() { (Child (Garmin) 'APPS').GetFolder }
function Logs() { (Child (Apps) 'LOGS').GetFolder }

if ($mode -eq 'install') {
    if (!(AppFiles (Logs))) {
        $log = Join-Path $env:TEMP "$name.TXT"
        [IO.File]::WriteAllText($log, "$name`r`n")
        (Logs).CopyHere($log, 20)
        WaitFor 'log file' { AppFiles (Logs) }
        Remove-Item $log
        "Created LOGS/$name.TXT"
    }
    $size = (Get-Item $path).Length
    (Apps).CopyHere($path, 20)
    WaitFor 'app copy' { AppFiles (Apps) | Where-Object { $_.ExtendedProperty('Size') -eq $size } }
    "Installed $name.prg, $size bytes"
} elseif ($mode -eq 'logs' -or $mode -eq 'backup') {
    $source = if ($mode -eq 'logs') { Logs } else { (Child (Apps) 'DATA').GetFolder }
    $files = @($source.Items() | Where-Object { !$_.IsFolder -and $_.Name -match "^($pattern|CIQ_LOG)" })
    $target = $shell.NameSpace($path)
    foreach ($f in $files) { $target.CopyHere($f, 20) }
    WaitFor 'log copy' { (Get-ChildItem $path).Count -ge $files.Count }
    Start-Sleep 1
    Get-ChildItem $path | ForEach-Object { "$($_.Name) $($_.Length) bytes" }
} elseif ($mode -eq 'activities') {
    # Only the named files, because the folder also holds activities of other apps.
    $names = $wanted -split ','
    $files = @((Child (Garmin) 'Activity').GetFolder.Items() | Where-Object { $names -contains ($_.Name -replace '\.fit$', '') })
    if (!$files) { 'No new activity files on the watch'; exit }
    $target = $shell.NameSpace($path)
    foreach ($f in $files) { $target.CopyHere($f, 20) }
    $size = ($files | ForEach-Object { $_.ExtendedProperty('Size') } | Measure-Object -Sum).Sum
    WaitFor 'activity copy' { (Get-ChildItem $path -Filter *.fit | Measure-Object -Property Length -Sum).Sum -ge $size }
    "$($files.Count) activity files"
} else { throw 'Usage: watch.ps1 install <prg> <name> | logs <folder> <name> | backup <folder> <name> | activities <folder> <name> <file,file>' }
