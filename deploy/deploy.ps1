[CmdletBinding(DefaultParameterSetName='Build')]
param(
    [Parameter(Mandatory,ParameterSetName='Current')][switch]$UseCurrentImage,
    [Parameter(Mandatory,ParameterSetName='Image')][string]$Image
)
. "$PSScriptRoot\common.ps1"
$lock = Enter-Release
try {
    if (!(Test-Path "$DeployRoot\.env") -or !(Select-String -Quiet -Path "$DeployRoot\.env" -Pattern '^EBK_SECURITY_SECRET_KEY=\S+')) {
        throw 'Missing deploy/.env or signing key'
    }
    if ($UseCurrentImage) {
        $Image = Invoke-Engine inspect $Container --format '{{.Config.Image}}'
    } elseif (!$Image) {
        & "$DeployRoot\build.ps1"
        $Image = "local/ezbookkeeping:$(git -C $DeployRoot rev-parse HEAD)"
    }
    $expected = Invoke-Engine image inspect $Image --format '{{.Id}}'
    if ($UseCurrentImage -and $expected -ne (Get-RunningImage)) { throw 'Current tag was changed' }
    Invoke-Stack config -q
    $backup = New-Snapshot
    try {
        Set-ReleaseImage $Image
        Start-Release $expected
        Write-Host "Healthy: $Image"
    } catch {
        $failure = $_
        Write-Warning 'Deployment failed. Restoring prior image and configuration.'
        Restore-Release $backup
        throw $failure
    }
} finally { $lock.Dispose() }
