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
$releasePlaceholderFound = $false
try {
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $archive = [System.IO.Compression.ZipFile]::OpenRead($resolvedPath)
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
$signatureVerified = $false
if ($RequireSigned) {
  if ($item.Name -match 'unsigned') {
    Write-Error 'BLOCKED: package filename identifies an unsigned package'; exit 3
  }
  $devEcoHome = if ($env:DEVECO_STUDIO_HOME) { $env:DEVECO_STUDIO_HOME } else { 'E:\DevEco Studio' }
  $java = Join-Path $devEcoHome 'jbr\bin\java.exe'
  $signTool = Join-Path $devEcoHome 'sdk\default\openharmony\toolchains\lib\hap-sign-tool.jar'
  if (-not (Test-Path -LiteralPath $java) -or -not (Test-Path -LiteralPath $signTool)) {
    Write-Error 'BLOCKED: DevEco signature verification tool was not found'; exit 3
  }
  $verifyDir = Join-Path ([System.IO.Path]::GetTempPath()) ("wave-sign-verify-$([System.Guid]::NewGuid().ToString('N'))")
  New-Item -ItemType Directory -Path $verifyDir | Out-Null
  try {
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    if ($item.Extension.ToLowerInvariant() -eq '.app') {
      $verifyOutput = & $java -jar $signTool verify-app -inFile $resolvedPath `
        -outCertChain (Join-Path $verifyDir 'cert-chain.cer') `
        -outProfile (Join-Path $verifyDir 'profile.p7b') 2>&1
    } else {
      $verifyOutput = & $java -jar $signTool verify-app -inFile $resolvedPath `
        -outCertChain (Join-Path $verifyDir 'cert-chain.cer') `
        -outProfile (Join-Path $verifyDir 'profile.p7b') 2>&1
    }
    $verifyExitCode = $LASTEXITCODE
    $ErrorActionPreference = $previousErrorActionPreference
    if ($verifyExitCode -ne 0) {
      Write-Error 'BLOCKED: HarmonyOS cryptographic signature verification failed'; exit 3
    }
    $signatureVerified = $true
  } finally {
    $ErrorActionPreference = 'Stop'
    if (Test-Path -LiteralPath $verifyDir) { Remove-Item -LiteralPath $verifyDir -Recurse -Force }
  }
}
Write-Host "PACKAGE=$resolvedPath"
Write-Host "SHA256=$($hash.Hash)"
Write-Host "SIZE_BYTES=$($item.Length)"
Write-Host "BUILT_UTC=$($item.LastWriteTimeUtc.ToString('o'))"
Write-Host "SIGNATURE_VERIFIED=$signatureVerified"
