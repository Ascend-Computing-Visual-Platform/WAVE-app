param(
  [switch]$AssembleApp,
  [string]$SigningConfigPath = ''
)

$ErrorActionPreference = 'Stop'
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = [System.IO.Path]::GetFullPath((Join-Path $scriptRoot '..\..'))
$trackedBuildProfilePath = Join-Path $projectRoot 'build-profile.json5'
$effectiveSigningPath = if ([string]::IsNullOrWhiteSpace($SigningConfigPath)) {
  Join-Path $projectRoot 'local-signing.json5'
} elseif ([System.IO.Path]::IsPathRooted($SigningConfigPath)) {
  [System.IO.Path]::GetFullPath($SigningConfigPath)
} else {
  [System.IO.Path]::GetFullPath((Join-Path $projectRoot $SigningConfigPath))
}

& (Join-Path $scriptRoot 'check-release-readiness.ps1') -SigningConfigPath $effectiveSigningPath
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# Never make release signing material part of the tracked source tree. The ignored
# local signing profile is injected only for the duration of this build and the
# tracked profile is restored in finally even when a build/test step fails.
& git -C $projectRoot diff --quiet -- build-profile.json5
if ($LASTEXITCODE -ne 0) {
  Write-Error 'BLOCKED: build-profile.json5 has local changes; refusing to overwrite it during signing injection'
  exit 3
}
if (-not (Test-Path -LiteralPath $effectiveSigningPath)) {
  Write-Error 'BLOCKED: local signing config was not found'
  exit 3
}

$trackedBuildProfile = Get-Content -Raw -LiteralPath $trackedBuildProfilePath
$localSigningProfile = Get-Content -Raw -LiteralPath $effectiveSigningPath

try {
  [System.IO.File]::WriteAllText($trackedBuildProfilePath, $localSigningProfile, [System.Text.UTF8Encoding]::new($false))

  $devEcoHome = if ($env:DEVECO_STUDIO_HOME) { $env:DEVECO_STUDIO_HOME } else { 'E:\DevEco Studio' }
  & (Join-Path $devEcoHome 'tools\ohpm\bin\ohpm.bat') install --all
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

  & (Join-Path $scriptRoot 'run-code-linter.ps1')
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

  & (Join-Path $projectRoot 'hvigorw.bat') test --mode module -p module=entry@default -p product=default --no-daemon
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

  if ($AssembleApp) {
    & (Join-Path $projectRoot 'hvigorw.bat') --mode project -p product=default `
      -p buildMode=release assembleApp --no-daemon
  } else {
    & (Join-Path $projectRoot 'hvigorw.bat') --mode module -p product=default `
      -p module=entry@default -p buildMode=release assembleHap --no-daemon
  }
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

  $extension = if ($AssembleApp) { '*.app' } else { '*.hap' }
  $searchRoot = if ($AssembleApp) { Join-Path $projectRoot 'build' } else { Join-Path $projectRoot 'entry\build' }
  $package = Get-ChildItem -LiteralPath $searchRoot -Recurse -File -Filter $extension |
    Where-Object { $_.Name -notmatch 'unsigned' } |
    Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
  if (-not $package) { Write-Error 'Release package was not produced'; exit 4 }

  & (Join-Path $scriptRoot 'verify-package.ps1') -PackagePath $package.FullName -RequireSigned -RequireResolvedReleaseConfig
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
  Write-Host "SIGNED_RELEASE_PACKAGE=$($package.FullName)"
} finally {
  [System.IO.File]::WriteAllText($trackedBuildProfilePath, $trackedBuildProfile, [System.Text.UTF8Encoding]::new($false))
}
