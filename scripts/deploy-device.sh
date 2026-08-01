#!/usr/bin/env bash
# WAVE Camera — Deploy to Device
# Requires: CLT installed, Huawei phone connected via USB with USB debugging enabled

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_DIR"

echo "=== WAVE Camera — Device Deployment ==="
echo ""

# Check hdc availability
if ! devecocli device list &>/dev/null; then
  echo "ERROR: Cannot access devices. Ensure:"
  echo "  1. Phone is connected via USB"
  echo "  2. USB debugging is enabled on the phone"
  echo "  3. DEVECO_CLI_CLT_PATH is set"
  exit 1
fi

# List devices
echo "--- Connected Devices ---"
devecocli device list

DEVICE_COUNT=$(devecocli device list 2>/dev/null | grep -c "device" || true)
if [ "$DEVICE_COUNT" -eq 0 ]; then
  echo ""
  echo "ERROR: No devices found."
  echo ""
  echo "  Troubleshooting:"
  echo "  1. Enable Developer Options on the phone"
  echo "  2. Enable USB Debugging"
  echo "  3. Accept the RSA key prompt on the phone"
  echo "  4. Try: devecocli device list"
  exit 1
fi

echo ""
echo "--- Building ---"
devecocli build

echo ""
echo "--- Installing ---"
devecocli run

echo ""
echo "═══════════════════════════════════════"
echo "  App installed and launched!"
echo "  View logs: devecocli log"
echo "  Screenshot: devecocli ui screenshot"
echo "═══════════════════════════════════════"

# Start log streaming
echo ""
echo "Starting log stream (Ctrl+C to stop)..."
devecocli log --level I
