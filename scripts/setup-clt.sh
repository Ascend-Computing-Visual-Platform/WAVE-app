#!/usr/bin/env bash
# WAVE Camera — CLT Setup Script
# Download the Command Line Tools from:
#   https://developer.huawei.com/consumer/cn/download/
# Then run: ./scripts/setup-clt.sh /path/to/command-line-tools-linux.zip

set -euo pipefail

CLT_DIR="${HOME}/.wave/clt"

if [ $# -lt 1 ]; then
  echo "Usage: $0 <path-to-clt-zip>"
  echo ""
  echo "  Download Command Line Tools from:"
  echo "  https://developer.huawei.com/consumer/cn/download/"
  echo ""
  echo "  Steps:"
  echo "  1. Register a Huawei Developer account"
  echo "  2. Navigate to 'HarmonyOS SDK' → 'Command Line Tools'"
  echo "  3. Download the Linux version"
  echo "  4. Run this script with the zip path"
  echo ""
  if [ -f "${CLT_DIR}/version.txt" ]; then
    echo "  CLT already installed at: ${CLT_DIR}"
    echo "  Version: $(head -1 ${CLT_DIR}/version.txt)"
    echo ""
    echo "  To reinstall, remove ${CLT_DIR} first."
  fi
  exit 1
fi

ZIP="$1"

if [ ! -f "$ZIP" ]; then
  echo "ERROR: File not found: $ZIP"
  exit 1
fi

echo "=== WAVE CLT Setup ==="

# Create directory
rm -rf "$CLT_DIR"
mkdir -p "$CLT_DIR"

# Extract
echo "Extracting $ZIP → $CLT_DIR ..."
if [[ "$ZIP" == *.zip ]]; then
  unzip -q "$ZIP" -d "$CLT_DIR"
elif [[ "$ZIP" == *.tar.gz ]] || [[ "$ZIP" == *.tgz ]]; then
  tar xzf "$ZIP" -C "$CLT_DIR"
else
  echo "ERROR: Unknown archive format. Expected .zip or .tar.gz"
  exit 1
fi

# Flatten if there's a single top-level directory
CONTENTS=$(ls -1 "$CLT_DIR")
if [ "$(echo "$CONTENTS" | wc -l)" -eq 1 ] && [ -d "$CLT_DIR/$CONTENTS" ]; then
  TMP=$(mktemp -d)
  mv "$CLT_DIR/$CONTENTS"/* "$TMP/"
  rm -rf "$CLT_DIR"
  mv "$TMP" "$CLT_DIR"
fi

# Verify installation
EXPECTED_FILES=(
  "version.txt"
  "ohpm/bin/pm-cli.js"
  "hvigor/bin/hvigorw.js"
  "sdk"
)

echo ""
echo "Verifying installation..."
ALL_OK=true
for f in "${EXPECTED_FILES[@]}"; do
  if [ -e "$CLT_DIR/$f" ]; then
    echo "  ✓  $f"
  else
    echo "  ✗  $f  MISSING"
    ALL_OK=false
  fi
done

if [ "$ALL_OK" != true ]; then
  echo ""
  echo "WARNING: Some expected files are missing."
  echo "The CLT structure may differ between versions."
  echo "Check that version.txt exists at: $CLT_DIR/version.txt"
fi

# Set environment variable
SHELL_RC=""
case "$SHELL" in
  *bash) SHELL_RC="$HOME/.bashrc" ;;
  *zsh)  SHELL_RC="$HOME/.zshrc"  ;;
esac

if [ -n "$SHELL_RC" ]; then
  if ! grep -q "DEVECO_CLI_CLT_PATH" "$SHELL_RC" 2>/dev/null; then
    echo "" >> "$SHELL_RC"
    echo "# WAVE — HarmonyOS Command Line Tools" >> "$SHELL_RC"
    echo "export DEVECO_CLI_CLT_PATH=$CLT_DIR" >> "$SHELL_RC"
    echo "  → Added DEVECO_CLI_CLT_PATH to $SHELL_RC"
  else
    echo "  → DEVECO_CLI_CLT_PATH already in $SHELL_RC"
  fi
fi

# Export for current session
export DEVECO_CLI_CLT_PATH="$CLT_DIR"

# Test devecocli
echo ""
echo "Testing devecocli..."
if devecocli --version >/dev/null 2>&1; then
  echo "  ✓  devecocli $(devecocli --version)"
  echo ""
  echo "═══════════════════════════════════════"
  echo "  CLT setup complete!"
  echo "  Run: source $SHELL_RC   (or restart terminal)"
  echo "  Then: cd /home/vedaru/Projects/WAVE-app"
  echo "        devecocli build"
  echo "═══════════════════════════════════════"
else
  echo "  ✗  devecocli could not use the CLT"
  echo "  Please verify the installation at: $CLT_DIR"
  exit 1
fi
