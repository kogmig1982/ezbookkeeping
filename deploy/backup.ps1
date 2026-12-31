. "$PSScriptRoot\common.ps1"
$lock = Enter-Release
try {
    $null = New-Snapshot
    Invoke-Engine start $Container
    Invoke-Stack up -d --no-recreate --wait --wait-timeout 90
} finally { $lock.Dispose() }
