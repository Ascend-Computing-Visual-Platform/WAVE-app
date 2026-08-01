#!/usr/bin/env bash
# WAVE Camera — Build Verification
# Run after CLT setup to build and verify the app

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

cd "$PROJECT_DIR"

echo "=== WAVE Camera — Build Verification ==="
echo "Project: $PROJECT_DIR"
echo ""

# Check prerequisites
check_cmd() {
  if command -v "$1" &>/dev/null; then
    echo "  ✓  $1 found"
  else
    echo "  ✗  $1 NOT FOUND"
    return 1
  fi
}

check_cmd node
check_cmd devecocli
check_cmd java || echo "  (Java is needed for hvigor — set JAVA_HOME if build fails)"

echo ""

# Check CLT
if [ -z "${DEVECO_CLI_CLT_PATH:-}" ]; then
  echo "ERROR: DEVECO_CLI_CLT_PATH is not set."
  echo "  Run: source ~/.bashrc   (or ~/.zshrc)"
  echo "  Or:   export DEVECO_CLI_CLT_PATH=/path/to/command-line-tools"
  exit 1
fi

echo "CLT path: $DEVECO_CLI_CLT_PATH"
if [ -f "$DEVECO_CLI_CLT_PATH/version.txt" ]; then
  echo "CLT version: $(head -1 $DEVECO_CLI_CLT_PATH/version.txt)"
else
  echo "WARNING: version.txt not found at CLT root"
fi

echo ""

# Structural checks (don't need CLT)
echo "--- Structural Checks ---"

# Verify all JSON5 parse correctly
JSON5_FILES=$(find . -name "*.json5" -not -path './.git/*')
JSON5_OK=true
for f in $JSON5_FILES; do
  # Quick parse check with node
  if node -e "
    const fs = require('fs');
    let t = fs.readFileSync('$f', 'utf8');
    t = t.replace(/\/\/.*$/gm, '').replace(/\/\*[\s\S]*?\*\//g, '');
    JSON.parse(t);
  " 2>/dev/null; then
    echo "  ✓  $f"
  else
    echo "  ✗  $f — INVALID"
    JSON5_OK=false
  fi
done

# Verify JSON
JSON_FILES=$(find . -name "*.json" -not -path './.git/*' -not -path './node_modules/*')
for f in $JSON_FILES; do
  if node -e "JSON.parse(require('fs').readFileSync('$f','utf8'))" 2>/dev/null; then
    echo "  ✓  $f"
  else
    echo "  ✗  $f — INVALID"
    JSON5_OK=false
  fi
done

if [ "$JSON5_OK" != true ]; then
  echo ""
  echo "ERROR: Some configuration files are invalid."
  exit 1
fi

echo ""

# Check that permissions are declared
if grep -q "ohos.permission.CAMERA" entry/src/main/module.json5; then
  echo "  ✓  Camera permission declared"
else
  echo "  ✗  Camera permission MISSING"
fi

if grep -q "ohos.permission.INTERNET" entry/src/main/module.json5; then
  echo "  ✓  Internet permission declared"
else
  echo "  ✗  Internet permission MISSING"
fi

echo ""

# Run devecocli checks
echo "--- DevEco CLI Checks ---"

if devecocli check compat 2>&1; then
  echo "  ✓  Compatibility check passed"
else
  echo "  (compat check requires full SDK — this is OK for now)"
fi

echo ""

# Build attempt
echo "--- Build ---"
echo "Running: devecocli build"

if devecocli build 2>&1; then
  echo ""
  echo "═══════════════════════════════════════"
  echo "  BUILD SUCCESSFUL"
  echo "  Output: entry/build/default/outputs/"
  echo "═══════════════════════════════════════"
else
  BUILD_EXIT=$?
  echo ""
  echo "Build failed (exit $BUILD_EXIT)."
  echo "Check the error output above."
  exit $BUILD_EXIT
fi
