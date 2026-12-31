$ErrorActionPreference = 'Stop'
Push-Location "$PSScriptRoot/.."
try {
foreach ($file in (Get-ChildItem deploy/*.ps1)) {
    $null = [scriptblock]::Create([IO.File]::ReadAllText($file.FullName))
}
foreach ($path in 'deploy/.env','deploy/.env.local','deploy/compose.override.yaml','deploy/key.pem') {
    git check-ignore -q -- $path
    if ($LASTEXITCODE) { throw "Unprotected path $path" }
}
if (git ls-files deploy/.env deploy/compose.override.yaml) { throw 'Private file tracked' }
if ((Get-Content deploy/check.sh -Raw).Contains("`r")) { throw 'check.sh must use LF' }
docker compose --env-file deploy/.env.example -f deploy/compose.yaml config --no-env-resolution -q
if ($LASTEXITCODE) { throw 'Invalid compose file' }
Write-Host 'Deployment checks passed'
} finally { Pop-Location }
