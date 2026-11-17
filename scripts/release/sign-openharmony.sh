#!/usr/bin/env bash
# Sign the OpenHarmony release HAP and APP with the AppGallery certificate.
# The unsigned APP is produced by `hvigorw assembleApp`; replacing only the
# inner HAP preserves pack.info and the original module layout.
set -euo pipefail

: "${SDK_HOME:?SDK_HOME is required}"
: "${SIGNING_P12:?SIGNING_P12 is required}"
: "${SIGNING_P7B:?SIGNING_P7B is required}"
: "${SIGNING_CHAIN_PEM:?SIGNING_CHAIN_PEM is required}"
: "${SIGNING_STORE_PASSWORD:?SIGNING_STORE_PASSWORD is required}"
: "${SIGNING_KEY_ALIAS:?SIGNING_KEY_ALIAS is required}"
: "${SIGNING_KEY_PASSWORD:?SIGNING_KEY_PASSWORD is required}"

ROOT="${GITHUB_WORKSPACE:-$(pwd)}"
WORK="${RUNNER_TEMP:-/tmp}/wave-openharmony-sign"
LIB="$SDK_HOME/toolchains/lib"
SIGN_TOOL="$LIB/hap-sign-tool.jar"
OUT_HAP="$WORK/wave-release-signed.hap"
OUT_APP="$WORK/wave-release-signed.app"
REPACKED_APP="$WORK/wave-release-repacked.app"

if [[ ! -f "$SIGN_TOOL" ]]; then
  echo "hap-sign-tool.jar not found at $SIGN_TOOL" >&2
  exit 1
fi

UNSIGNED_HAP=$(find "$ROOT/entry/build" -type f -name '*-unsigned.hap' | head -n 1)
UNSIGNED_APP=$(find "$ROOT/build" -type f -name '*-unsigned.app' | head -n 1)
if [[ -z "$UNSIGNED_HAP" || ! -f "$UNSIGNED_HAP" ]]; then
  echo "Unsigned HAP not found under $ROOT/entry/build" >&2
  exit 1
fi
if [[ -z "$UNSIGNED_APP" || ! -f "$UNSIGNED_APP" ]]; then
  echo "Unsigned APP not found under $ROOT/build" >&2
  exit 1
fi

rm -rf "$WORK"
mkdir -p "$WORK"

sign() {
  local input="$1" output="$2"
  shift 2
  java -jar "$SIGN_TOOL" sign-app \
    -mode localSign \
    -keyAlias "$SIGNING_KEY_ALIAS" \
    -keyPwd "$SIGNING_KEY_PASSWORD" \
    -appCertFile "$SIGNING_CHAIN_PEM" \
    -profileFile "$SIGNING_P7B" \
    -inFile "$input" \
    -signAlg SHA256withECDSA \
    -keystoreFile "$SIGNING_P12" \
    -keystorePwd "$SIGNING_STORE_PASSWORD" \
    -outFile "$output" \
    "$@"
}

echo "Signing HAP: $UNSIGNED_HAP"
sign "$UNSIGNED_HAP" "$OUT_HAP" -compatibleVersion 20 -signCode 1

echo "Replacing inner HAP in APP: $UNSIGNED_APP"
cp "$UNSIGNED_APP" "$REPACKED_APP"
cp "$OUT_HAP" "$WORK/entry-default.hap"
( cd "$WORK" && zip -j "$REPACKED_APP" entry-default.hap >/dev/null )

echo "Signing APP"
sign "$REPACKED_APP" "$OUT_APP" -signCode 1

echo "Verifying APP"
java -jar "$SIGN_TOOL" verify-app \
  -inFile "$OUT_APP" \
  -outCertChain "$WORK/app-verify-chain.cer" \
  -outProfile "$WORK/app-verify-profile.p7b"

echo "Verifying inner HAP"
mkdir -p "$WORK/check"
unzip -o "$OUT_APP" -d "$WORK/check" >/dev/null
java -jar "$SIGN_TOOL" verify-app \
  -inFile "$WORK/check/entry-default.hap" \
  -outCertChain "$WORK/check/inner-chain.cer" \
  -outProfile "$WORK/check/inner-profile.p7b"

echo "SIGNED_APP=$OUT_APP" >> "${GITHUB_ENV:-/dev/null}"
ls -l "$OUT_APP"
sha256sum "$OUT_APP"
echo "SIGN_OPENHARMONY_APP_DONE"
