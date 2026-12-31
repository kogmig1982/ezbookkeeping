param([string]$BackupId)
. "$PSScriptRoot\common.ps1"
$lock = Enter-Release
try {
    if (!$BackupId) { $BackupId = Get-Content "$BackupRoot\latest.txt" -First 1 }
    Save-ReleaseFiles "$BackupRoot\before-restore-$([guid]::NewGuid())"
    Restore-Release $BackupId
} finally { $lock.Dispose() }
