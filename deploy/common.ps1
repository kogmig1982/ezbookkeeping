$ErrorActionPreference = 'Stop'
$DeployRoot = $PSScriptRoot
$RuntimeRoot = 'D:\code\other\ezbookkeeping-runtime'
$BackupRoot = Join-Path $RuntimeRoot 'backups'
$Project = 'ezbookkeeping'
$Container = "$Project-ezbookkeeping-1"
$LocalUrl = 'http://127.0.0.1:18065/'
$PublicUrl = 'https://ezbookkeeping.kogmig.top/'

function Invoke-Engine {
    & docker @args
    if ($LASTEXITCODE) { throw "Docker failed ($($args[0]), exit $LASTEXITCODE)" }
}

function Invoke-Stack {
    $params = @('compose','--project-directory',$DeployRoot,'-p',$Project,'-f',"$DeployRoot\compose.yaml")
    if (Test-Path "$DeployRoot\compose.override.yaml") { $params += @('-f',"$DeployRoot\compose.override.yaml") }
    Invoke-Engine @params @args
}

function Enter-Release {
    if ($DeployRoot -ne 'D:\code\other\ezbookkeeping\deploy') { throw 'Run from the designated deployment checkout' }
    if (!(Test-Path "$RuntimeRoot\data\ezbookkeeping.db" -PathType Leaf)) { throw 'Existing SQLite database required' }
    $null = New-Item -ItemType Directory -Path $BackupRoot -Force
    return [IO.File]::Open("$BackupRoot\release.lock",'OpenOrCreate','ReadWrite','None')
}

function Get-RunningImage {
    $mounts = Invoke-Engine inspect $Container --format '{{json .Mounts}}' | ConvertFrom-Json
    foreach ($dir in 'data','storage','log') {
        $mount = $mounts | Where-Object Destination -eq "/ezbookkeeping/$dir"
        if (!$mount -or $mount.Source.Replace('/','\') -ne "$RuntimeRoot\$dir") { throw "Unexpected $dir mount" }
    }
    return (Invoke-Engine inspect $Container --format '{{.Image}}')
}

function Set-ReleaseImage([string]$Image) {
    if ($Image -notmatch '^[a-zA-Z0-9./:_-]+$') { throw 'Invalid image reference' }
    @('services:', '  ezbookkeeping:', "    image: $Image") |
        Set-Content "$DeployRoot\compose.override.yaml" -Encoding ascii
}

function Save-ReleaseFiles([string]$Target) {
    $null = New-Item -ItemType Directory -Path $Target
    foreach ($file in 'compose.yaml','check.sh','.env') {
        Copy-Item -LiteralPath "$DeployRoot\$file" -Destination $Target -Force
    }
}

function Start-Release([string]$Expected) {
    Invoke-Stack config -q
    Invoke-Stack up -d --force-recreate --wait --wait-timeout 100 | Out-Host
    if ((Get-RunningImage) -ne $Expected) { throw 'Unexpected image or mounts' }
    foreach ($url in $LocalUrl,$PublicUrl) {
        $ok = $false
        for ($i=0; $i -lt 5; $i++) {
            try {
                $page = Invoke-WebRequest -UseBasicParsing -Uri $url -TimeoutSec 10
                if ($page.StatusCode -eq 200 -and $page.Content -match '<title>ezBookkeeping</title>') {
                    $ok = $true
                    break
                }
            } catch { Write-Warning "Endpoint not ready: $url" }
            Start-Sleep -Seconds 2
        }
        if (!$ok) { throw "Health check failed: $url" }
    }
    $stamp = 'healthy-' + (Get-Date -Format yyyyMMdd-HHmmss-fff)
    Save-ReleaseFiles "$BackupRoot\$stamp"
    $Expected | Set-Content "$BackupRoot\$stamp\image.id" -Encoding ascii
    $stamp | Set-Content "$BackupRoot\current.txt" -Encoding ascii
}

function New-Snapshot {
    $image = Get-RunningImage
    $id = 'backup-' + (Get-Date -Format yyyyMMdd-HHmmss-fff)
    $dest = Join-Path $BackupRoot $id
    $null = New-Item -ItemType Directory -Path $dest
    $last = "$BackupRoot\current.txt"
    if (Test-Path $last) {
        $source = Join-Path $BackupRoot (Get-Content $last -First 1)
        if ((Get-Content "$source\image.id" -First 1) -ne $image) { throw 'Running image differs from last verified release' }
        Copy-Item -LiteralPath $source -Destination "$dest\release" -Recurse -Force
    } else {
        Save-ReleaseFiles "$dest\release"
        $image | Set-Content "$dest\release\image.id" -Encoding ascii
    }
    Invoke-Engine image tag $image "local/$Project-rollback:$id"
    Invoke-Engine stop -t 30 $Container | Out-Host
    try {
        foreach ($dir in 'data','storage') {
            Copy-Item -LiteralPath "$RuntimeRoot\$dir" -Destination $dest -Recurse -Force
            foreach ($file in Get-ChildItem -LiteralPath "$RuntimeRoot\$dir" -Recurse -File -Force) {
                $relative = $file.FullName.Substring($RuntimeRoot.Length)
                if ((Get-FileHash -LiteralPath $file.FullName).Hash -ne (Get-FileHash -LiteralPath "$dest$relative").Hash) {
                    throw "Snapshot checksum failed for $dir"
                }
            }
        }
        $id | Set-Content "$BackupRoot\latest.txt" -Encoding ascii
        Write-Host "Verified snapshot $dest"
        return $id
    } catch {
        Invoke-Engine start $Container | Out-Host
        throw
    }
}

function Restore-Release([string]$Id) {
    if ($Id -notmatch '^backup-\d{8}-\d{6}-\d{3}$') { throw 'Invalid backup ID' }
    $dir = "$BackupRoot\$Id\release"
    $image = Get-Content "$dir\image.id" -First 1
    $tag = "local/$Project-rollback:$Id"
    if ((Invoke-Engine image inspect $tag --format '{{.Id}}') -ne $image) { throw 'Rollback image mismatch' }
    foreach ($file in 'compose.yaml','check.sh','.env') {
        Copy-Item -LiteralPath "$dir\$file" -Destination $DeployRoot -Force
    }
    # Keep pre-migration snapshots immutable. Rebase only the restored manifest.
    $manifest = Join-Path $DeployRoot 'compose.yaml'
    $yaml = [IO.File]::ReadAllText($manifest)
    $yaml = $yaml.Replace('D:/tools/ezBookkeeping/', $RuntimeRoot.Replace('\','/') + '/')
    [IO.File]::WriteAllText($manifest, $yaml, [Text.UTF8Encoding]::new($false))
    Set-ReleaseImage $tag
    Start-Release $image
    Write-Host "Restored release from $Id. Database and storage were not overwritten."
}
