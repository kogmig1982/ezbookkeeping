# Build only committed files, without .git or any local runtime configuration.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$rev = git -C $root rev-parse HEAD
if ($LASTEXITCODE -or $rev -notmatch '^[0-9a-f]{40}$') { throw 'Cannot identify source commit' }
if (git -C $root status --porcelain) { throw 'Commit changes before building' }
$tag = "local/ezbookkeeping:$rev"
$archive = Join-Path ([IO.Path]::GetTempPath()) ("ezbk-" + [guid]::NewGuid() + ".tar")
try {
    git -C $root -c core.autocrlf=false archive --format=tar "--output=$archive" $rev
    if ($LASTEXITCODE) { throw 'Archive failed' }
    $argsList = @('build','--label',"org.opencontainers.image.revision=$rev",'--build-arg',
        "SOURCE_REVISION=$($rev.Substring(0,7))",'--build-arg','RELEASE_BUILD=1',
        '--build-arg','BUILD_PIPELINE=1','--build-arg','BUILD_NODE_OPTIONS=--max-old-space-size=6144',
        '-t',$tag,'-')
    $p = Start-Process -FilePath (Get-Command docker.exe).Source -ArgumentList $argsList -NoNewWindow -Wait -PassThru -RedirectStandardInput $archive
    if ($p.ExitCode) { throw 'Docker build failed' }
    $version = docker run --rm $tag ./ezbookkeeping --version
    if ($LASTEXITCODE -or $version -notmatch $rev.Substring(0,7)) { throw 'Build revision mismatch' }
    Write-Host "$version -> $tag"
} finally {
    if (Test-Path -LiteralPath $archive) { Remove-Item -LiteralPath $archive }
}
