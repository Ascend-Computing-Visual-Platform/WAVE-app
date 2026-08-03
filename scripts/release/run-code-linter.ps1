param(
  [string]$DevEcoHome = $(if ($env:DEVECO_STUDIO_HOME) { $env:DEVECO_STUDIO_HOME } else { 'E:\DevEco Studio' })
)

$ErrorActionPreference = 'Stop'
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = [System.IO.Path]::GetFullPath((Join-Path $scriptRoot '..\..'))
$node = Join-Path $DevEcoHome 'tools\node\node.exe'
$linter = Join-Path $DevEcoHome 'plugins\codelinter\index.js'
$sdkRoot = Join-Path $DevEcoHome 'sdk'
$pathsFile = Join-Path $scriptRoot 'codelinter-paths.json'

foreach ($requiredPath in @($node, $linter, $sdkRoot, $pathsFile)) {
  if (-not (Test-Path -LiteralPath $requiredPath)) {
    Write-Error "CodeLinter dependency was not found: $requiredPath"
    exit 2
  }
}

$arguments = @(
  $linter,
  '--project', $projectRoot,
  '--dir', $pathsFile,
  '--isTooManyFiles', 'true',
  '--config', (Join-Path $projectRoot 'code-linter.json5'),
  '--sdkPath', $sdkRoot,
  '--sdkNumberVersion', '24',
  '--sdkStringVersion', '6.1.1',
  '--product', 'default',
  '--workdir', (Join-Path $DevEcoHome 'plugins\codelinter'),
  '--logPath', (Join-Path $projectRoot '.codelinter.log'),
  '--inIde', 'false',
  '--language', 'cn'
)

Push-Location $projectRoot
try {
  & $node @arguments
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
} finally {
  Pop-Location
}
Write-Host 'CODELINTER=PASS'
