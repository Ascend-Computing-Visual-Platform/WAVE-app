param(
  [switch]$CodeOnly,
  [switch]$SkipToolchain,
  [string]$SigningConfigPath = ''
)

$ErrorActionPreference = 'Stop'
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = [System.IO.Path]::GetFullPath((Join-Path $scriptRoot '..\..'))
$failures = [System.Collections.Generic.List[string]]::new()
$warnings = [System.Collections.Generic.List[string]]::new()

function Add-Failure([string]$Message) { $failures.Add($Message) }
function Add-Warning([string]$Message) { $warnings.Add($Message) }

$appConfig = Get-Content -Raw -LiteralPath (Join-Path $projectRoot 'AppScope\app.json5') | ConvertFrom-Json
if ($appConfig.app.bundleName -ne 'com.wavecloud.mobile') { Add-Failure 'Bundle Name must remain com.wavecloud.mobile' }
if ([int]$appConfig.app.versionCode -lt 1) { Add-Failure 'versionCode must be a positive integer' }
if ([string]::IsNullOrWhiteSpace([string]$appConfig.app.versionName)) { Add-Failure 'versionName is missing' }

$moduleConfigText = Get-Content -Raw -LiteralPath (Join-Path $projectRoot 'entry\src\main\module.json5')
$declaredPermissions = [regex]::Matches($moduleConfigText, 'ohos\.permission\.[A-Z_]+') |
  ForEach-Object { $_.Value } | Sort-Object -Unique
$permissionAllowList = @('ohos.permission.CAMERA', 'ohos.permission.GET_NETWORK_INFO', 'ohos.permission.INTERNET')
foreach ($permission in $declaredPermissions) {
  if ($permission -notin $permissionAllowList) { Add-Failure "Unexpected permission: $permission" }
}
if ($moduleConfigText -notmatch '"deviceTypes"\s*:\s*\[\s*"phone"\s*\]') {
  Add-Failure 'Only phone may be declared as a device type'
}

$moduleBuildProfile = Get-Content -Raw -LiteralPath (Join-Path $projectRoot 'entry\build-profile.json5')
$expectedProductionApi = 'https://wave-acvp-cloud.site/api/v1'
if ($moduleBuildProfile -notmatch ('"API_BASE_URL"\s*:\s*"' + [regex]::Escape($expectedProductionApi) + '"')) {
  Add-Failure "Release API base URL must be fixed to $expectedProductionApi"
}
if ($moduleBuildProfile -match '@param:waveReleaseApiBaseUrl') {
  Add-Failure 'Release API placeholder must not remain in the module build profile'
}
foreach ($flag in @('ALLOW_CUSTOM_API_ADDRESS', 'ENABLE_MOCK_GRANT_UI', 'ENABLE_INTERNAL_DIAGNOSTICS')) {
  if ($moduleBuildProfile -notmatch ('"' + $flag + '"\s*:\s*false')) {
    Add-Failure "Release flag $flag must be false"
  }
}

try { $uri = [System.Uri]::new($expectedProductionApi) } catch { Add-Failure 'Production API URL is invalid'; $uri = $null }
if ($uri) {
  if ($uri.Scheme -ne 'https') { Add-Failure 'Production API must use HTTPS' }
  if (-not $uri.AbsolutePath.TrimEnd('/').EndsWith('/api/v1')) { Add-Failure 'Production API must end in /api/v1' }
}

$trackedFiles = & git -C $projectRoot ls-files
if ($LASTEXITCODE -ne 0) { Add-Failure 'Unable to enumerate tracked files' }
$forbiddenExtensions = '\.(p12|p7b|cer|pem|key|jks|keystore|profile)$'
foreach ($relativePath in $trackedFiles) {
  if ($relativePath -match $forbiddenExtensions) { Add-Failure "Signing or key material is tracked: $relativePath" }
  $fullPath = Join-Path $projectRoot $relativePath
  if ((Test-Path -LiteralPath $fullPath) -and (Get-Item -LiteralPath $fullPath).Length -gt 20MB) {
    Add-Failure "Tracked file exceeds 20 MB: $relativePath"
  }
}

$sourceFiles = $trackedFiles | Where-Object { $_ -match '\.(ets|ts|json5|ps1|bat)$' }
foreach ($relativePath in $sourceFiles) {
  $fullPath = Join-Path $projectRoot $relativePath
  if (-not (Test-Path -LiteralPath $fullPath)) { continue }
  $text = Get-Content -Raw -LiteralPath $fullPath
  $endpointScanText = $text
  if ($relativePath -in @('entry/src/main/ets/pages/Index.ets', 'entry\src\main\ets\pages\Index.ets')) {
    # This constant is a cache-migration sentinel only; it is never used as an active API target.
    $endpointScanText = [regex]::Replace(
      $endpointScanText,
      "(?m)^\s*const\s+LEGACY_LOCAL_API_ADDRESS\s*:\s*string\s*=\s*'[^']*';\s*$",
      ''
    )
  }
  if ($relativePath -notin @('entry/build-profile.json5', 'entry\build-profile.json5') -and
    $endpointScanText -match '(?i)http://(localhost|127\.0\.0\.1|10\.0\.2\.2|10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.|[a-z0-9.-]+\.[a-z]{2,})') {
    Add-Failure "Development endpoint found outside the debug build profile: $relativePath"
  }
  if ($text -match '(?i)C:\\Users\\[^<\s]+') { Add-Failure "Personal absolute path found: $relativePath" }
  if ($text -match '(?i)Bearer\s+[A-Za-z0-9_-]{24,}\.[A-Za-z0-9_-]{16,}') {
    Add-Failure "Possible bearer credential found: $relativePath"
  }
}

if (-not $SkipToolchain) {
  $devEcoHome = if ($env:DEVECO_STUDIO_HOME) { $env:DEVECO_STUDIO_HOME } else { 'E:\DevEco Studio' }
  if (-not (Test-Path -LiteralPath (Join-Path $devEcoHome 'tools\hvigor\bin\hvigorw.bat'))) {
    Add-Failure 'DevEco Studio/Hvigor was not found'
  }
  $sdkRoot = Join-Path $devEcoHome 'sdk\default'
  if (-not (Test-Path -LiteralPath $sdkRoot)) { Add-Failure 'HarmonyOS SDK was not found' }
}

$trackedProjectProfilePath = Join-Path $projectRoot 'build-profile.json5'
$trackedProjectProfile = Get-Content -Raw -LiteralPath $trackedProjectProfilePath
if ($trackedProjectProfile -notmatch '"signingConfigs"\s*:\s*\[\s*\]') {
  Add-Failure 'Tracked build-profile.json5 must not contain release signing material; use ignored local-signing.json5'
}

$effectiveSigningPath = if ([string]::IsNullOrWhiteSpace($SigningConfigPath)) {
  Join-Path $projectRoot 'local-signing.json5'
} elseif ([System.IO.Path]::IsPathRooted($SigningConfigPath)) {
  [System.IO.Path]::GetFullPath($SigningConfigPath)
} else {
  [System.IO.Path]::GetFullPath((Join-Path $projectRoot $SigningConfigPath))
}

if (-not (Test-Path -LiteralPath $effectiveSigningPath)) {
  if ($CodeOnly) { Add-Warning 'BLOCKED: ignored local release signing config is not configured' }
  else { Add-Failure 'BLOCKED: ignored local release signing config is not configured' }
} else {
  $signingConfig = Get-Content -Raw -LiteralPath $effectiveSigningPath
  if ($signingConfig -notmatch '"signingConfigs"\s*:\s*\[\s*\{' -or
    $signingConfig -notmatch '"signingConfig"\s*:\s*"default"') {
    Add-Failure 'Local signing config does not contain a default HarmonyOS signing configuration'
  }

  $rootPrefix = $projectRoot.TrimEnd('\\') + '\\'
  if ($effectiveSigningPath.StartsWith($rootPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
    $relativeSigningPath = $effectiveSigningPath.Substring($rootPrefix.Length).Replace('\\', '/')
    & git -C $projectRoot ls-files --error-unmatch -- $relativeSigningPath *> $null
    if ($LASTEXITCODE -eq 0) { Add-Failure "Local signing config must not be tracked: $relativeSigningPath" }
    & git -C $projectRoot check-ignore -q -- $relativeSigningPath
    if ($LASTEXITCODE -ne 0) { Add-Failure "Local signing config must be covered by .gitignore: $relativeSigningPath" }
  }
}

foreach ($warning in $warnings) { Write-Warning $warning }
if ($failures.Count -gt 0) {
  foreach ($failure in $failures) { Write-Error $failure -ErrorAction Continue }
  Write-Host "RELEASE_READINESS=BLOCKED ($($failures.Count) failure(s))"
  exit 2
}
$readinessState = if ($CodeOnly) { 'CODE_ONLY_PASS' } else { 'PASS' }
Write-Host "RELEASE_READINESS=$readinessState"
Write-Host "Bundle=$($appConfig.app.bundleName) Version=$($appConfig.app.versionName) ($($appConfig.app.versionCode))"
