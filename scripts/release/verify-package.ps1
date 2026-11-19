param(
  [Parameter(Mandatory = $true)][string]$PackagePath,
  [switch]$RequireSigned,
  [switch]$RequireResolvedReleaseConfig
)

$ErrorActionPreference = 'Stop'
$resolvedPath = (Resolve-Path -LiteralPath $PackagePath).Path
$item = Get-Item -LiteralPath $resolvedPath
if ($item.Extension.ToLowerInvariant() -notin @('.hap', '.app')) {
  Write-Error 'Package must be a HAP or APP file'; exit 2
}
$hash = Get-FileHash -Algorithm SHA256 -LiteralPath $resolvedPath
if ($RequireSigned -or $RequireResolvedReleaseConfig) {
  # Inspect decompressed inner HAPs as well; scanning only the APP ZIP bytes
  # misses placeholders and invalid device declarations inside nested archives.
  $expectedApi = if ($env:WAVE_RELEASE_API_BASE_URL) { $env:WAVE_RELEASE_API_BASE_URL } else { 'https://wave-acvp-cloud.site/api/v1' }
  & python (Join-Path $PSScriptRoot 'check-appgallery-package.py') $resolvedPath --expected-api $expectedApi
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}
$signatureEntries = @()
$releasePlaceholderFound = $false
try {
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $archive = [System.IO.Compression.ZipFile]::OpenRead($resolvedPath)
  $signatureEntries = $archive.Entries | Where-Object { $_.FullName -match '^(META-INF|signature)/' }
  foreach ($entry in $archive.Entries) {
    if ($entry.Length -eq 0 -or $entry.Length -gt 50MB) { continue }
    $stream = $entry.Open()
    try {
      $reader = [System.IO.StreamReader]::new($stream, [System.Text.Encoding]::UTF8, $true)
      try {
        if ($reader.ReadToEnd().Contains('@param:waveReleaseApiBaseUrl')) {
          $releasePlaceholderFound = $true
          break
        }
      } finally { $reader.Dispose() }
    } finally { $stream.Dispose() }
  }
} catch {
  Write-Error 'Package is not a readable HarmonyOS archive'; exit 2
} finally {
  if ($archive) { $archive.Dispose() }
}
if (($RequireSigned -or $RequireResolvedReleaseConfig) -and $releasePlaceholderFound) {
  Write-Error 'BLOCKED: package still contains the unresolved release API placeholder'; exit 3
}
if ($RequireSigned -and ($item.Name -match 'unsigned' -or $signatureEntries.Count -eq 0)) {
  Write-Error 'BLOCKED: package is unsigned and cannot be called a formal release package'; exit 3
}
Write-Host "PACKAGE=$resolvedPath"
Write-Host "SHA256=$($hash.Hash)"
Write-Host "SIZE_BYTES=$($item.Length)"
Write-Host "BUILT_UTC=$($item.LastWriteTimeUtc.ToString('o'))"
Write-Host "SIGNATURE_ENTRIES=$($signatureEntries.Count)"
