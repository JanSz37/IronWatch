# Usage: watch.ps1 install <prg> | logs <folder> | backup <folder>
# Talks to the watch over USB (MTP). Only touches IronLog files.
param([string]$mode, [string]$path)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$shell = New-Object -ComObject Shell.Application
function Child($folder, $name) { $folder.Items() | Where-Object { $_.Name -ieq $name } | Select-Object -First 1 }
# Explorer may hide extensions, so files are matched by base name.
function IronLogFiles($folder) { $folder.Items() | Where-Object { !$_.IsFolder -and $_.Name -match '^IronLog(\.|$)' } }
function WaitFor($what, $test) {
    for ($i = 0; $i -lt 60; $i++) { if (& $test) { return }; Start-Sleep -Milliseconds 500 }
    throw "Timeout: $what"
}
$watch = $shell.NameSpace(17).Items() | Where-Object { $_.Name -match 'fenix 7X Pro' } | Select-Object -First 1
if (!$watch) { throw 'Watch not found. Connect it by USB and unlock it.' }
# Opened again on every use, because a folder object can keep an old file list.
function Apps() { (Child (Child ($watch.GetFolder.Items() | Select-Object -First 1).GetFolder 'GARMIN').GetFolder 'APPS').GetFolder }
function Logs() { (Child (Apps) 'LOGS').GetFolder }

if ($mode -eq 'install') {
    if (!(IronLogFiles (Logs))) {
        $log = Join-Path $env:TEMP 'IronLog.TXT'
        [IO.File]::WriteAllText($log, "IronLog`r`n")
        (Logs).CopyHere($log, 20)
        WaitFor 'log file' { IronLogFiles (Logs) }
        Remove-Item $log
        'Created LOGS/IronLog.TXT'
    }
    $size = (Get-Item $path).Length
    (Apps).CopyHere($path, 20)
    WaitFor 'app copy' { IronLogFiles (Apps) | Where-Object { $_.ExtendedProperty('Size') -eq $size } }
    "Installed IronLog.prg, $size bytes"
} elseif ($mode -eq 'logs' -or $mode -eq 'backup') {
    $source = if ($mode -eq 'logs') { Logs } else { (Child (Apps) 'DATA').GetFolder }
    $files = @($source.Items() | Where-Object { !$_.IsFolder -and $_.Name -match '^(IronLog|CIQ_LOG)' })
    $target = $shell.NameSpace($path)
    foreach ($f in $files) { $target.CopyHere($f, 20) }
    WaitFor 'log copy' { (Get-ChildItem $path).Count -ge $files.Count }
    Start-Sleep 1
    Get-ChildItem $path | ForEach-Object { "$($_.Name) $($_.Length) bytes" }
} else { throw 'Usage: watch.ps1 install <prg> | logs <folder> | backup <folder>' }
