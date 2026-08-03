$ErrorActionPreference = 'Stop'
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = [System.IO.Path]::GetFullPath((Join-Path $scriptRoot '..\..'))

& (Join-Path $scriptRoot 'check-release-readiness.ps1') -CodeOnly -SkipToolchain
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$jsonFiles = Get-ChildItem -LiteralPath $projectRoot -Recurse -File |
  Where-Object {
    $_.Extension -in @('.json', '.json5') -and
    $_.FullName -notmatch '[\\/](oh_modules|build|\.hvigor)[\\/]'
  }
foreach ($file in $jsonFiles) {
  try { Get-Content -Raw -LiteralPath $file.FullName | ConvertFrom-Json | Out-Null }
  catch { Write-Error "Invalid JSON/JSON5 file: $($file.FullName.Substring($projectRoot.Length + 1))"; exit 2 }
}

$markdownFiles = Get-ChildItem -LiteralPath $projectRoot -Recurse -File -Filter '*.md' |
  Where-Object { $_.FullName -notmatch '[\\/](oh_modules|build|\.hvigor)[\\/]' }
foreach ($file in $markdownFiles) {
  $text = Get-Content -Raw -LiteralPath $file.FullName
  foreach ($match in [regex]::Matches($text, '\[[^\]]+\]\(([^)]+)\)')) {
    $target = $match.Groups[1].Value.Trim('<', '>')
    if ($target -match '^(https?://|mailto:|#)' -or $target.Contains('://')) { continue }
    $pathOnly = $target.Split('#')[0]
    if ([string]::IsNullOrWhiteSpace($pathOnly)) { continue }
    $resolved = Join-Path $file.DirectoryName $pathOnly
    if (-not (Test-Path -LiteralPath $resolved)) {
      Write-Error "Broken local Markdown link in $($file.Name): $target"; exit 2
    }
  }
}
Write-Host "STATIC_RELEASE_CHECK=PASS JSON=$($jsonFiles.Count) Markdown=$($markdownFiles.Count)"
