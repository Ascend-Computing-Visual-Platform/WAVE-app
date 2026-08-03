param(
  [string]$PackagePath = ''
)

$ErrorActionPreference = 'Stop'
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = [System.IO.Path]::GetFullPath((Join-Path $scriptRoot '..\..'))
$stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMdd-HHmmssZ')
$evidenceDir = Join-Path $projectRoot "release-evidence\$stamp"
New-Item -ItemType Directory -Path $evidenceDir | Out-Null

$commit = (& git -C $projectRoot rev-parse HEAD).Trim()
$branch = (& git -C $projectRoot branch --show-current).Trim()
$status = & git -C $projectRoot status --short
@(
  "collected_utc=$((Get-Date).ToUniversalTime().ToString('o'))",
  "branch=$branch",
  "commit=$commit",
  "bundle=com.wavecloud.mobile",
  "device_acceptance=BLOCKED_BY_DEVICE",
  "signed_release=NOT_VERIFIED"
) | Set-Content -LiteralPath (Join-Path $evidenceDir 'summary.txt') -Encoding utf8
$status | Set-Content -LiteralPath (Join-Path $evidenceDir 'git-status.txt') -Encoding utf8

& (Join-Path $scriptRoot 'check-release-readiness.ps1') -CodeOnly *>&1 |
  Set-Content -LiteralPath (Join-Path $evidenceDir 'code-readiness.txt') -Encoding utf8
if ($PackagePath) {
  & (Join-Path $scriptRoot 'verify-package.ps1') -PackagePath $PackagePath *>&1 |
    Set-Content -LiteralPath (Join-Path $evidenceDir 'package.txt') -Encoding utf8
}
Write-Host "EVIDENCE_DIR=$evidenceDir"
