param(
  [switch]$AssembleApp
)

$ErrorActionPreference = 'Stop'
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = [System.IO.Path]::GetFullPath((Join-Path $scriptRoot '..\..'))
& (Join-Path $scriptRoot 'check-release-readiness.ps1')
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$buildProfile = Get-Content -Raw -LiteralPath (Join-Path $projectRoot 'build-profile.json5')
if ($buildProfile -match '"signingConfigs"\s*:\s*\[\s*\]') {
  Write-Error 'BLOCKED: release signing credentials are not configured in the local DevEco Signing Config'
  exit 3
}

$devEcoHome = if ($env:DEVECO_STUDIO_HOME) { $env:DEVECO_STUDIO_HOME } else { 'E:\DevEco Studio' }
& (Join-Path $devEcoHome 'tools\ohpm\bin\ohpm.bat') install --all
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& (Join-Path $scriptRoot 'run-code-linter.ps1')
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& (Join-Path $projectRoot 'hvigorw.bat') test --mode module -p module=entry@default -p product=default --no-daemon
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$task = if ($AssembleApp) { 'assembleApp' } else { 'assembleHap' }
& (Join-Path $projectRoot 'hvigorw.bat') $task --mode module -p product=default `
  -p module=entry@default -p buildMode=release --no-daemon
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$extension = if ($AssembleApp) { '*.app' } else { '*.hap' }
$package = Get-ChildItem -LiteralPath (Join-Path $projectRoot 'entry\build') -Recurse -File -Filter $extension |
  Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
if (-not $package) { Write-Error 'Release package was not produced'; exit 4 }
& (Join-Path $scriptRoot 'verify-package.ps1') -PackagePath $package.FullName -RequireSigned
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Write-Host "SIGNED_RELEASE_PACKAGE=$($package.FullName)"
