#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

if [ ! -d "VoiceDriveMusic.xcodeproj" ]; then
  xcodegen generate
fi

DERIVED_DATA="$ROOT_DIR/build/DerivedDataDevice"
OUT_DIR="$ROOT_DIR/build/ipa"
rm -rf "$DERIVED_DATA" "$OUT_DIR"
mkdir -p "$OUT_DIR"

echo "==> [1/3] Compilando VoiceDriveMusic (Release / iphoneos arm64, sem assinatura)..."
xcodebuild build \
  -project VoiceDriveMusic.xcodeproj \
  -scheme VoiceDriveMusic \
  -configuration Release \
  -sdk iphoneos \
  -destination "generic/platform=iOS" \
  -derivedDataPath "$DERIVED_DATA" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGN_ENTITLEMENTS="" \
  DEVELOPMENT_TEAM=""

APP_PATH="$DERIVED_DATA/Build/Products/Release-iphoneos/VoiceDriveMusic.app"
if [ ! -d "$APP_PATH" ]; then
  echo "ERRO: VoiceDriveMusic.app não encontrado em $APP_PATH"
  exit 1
fi

echo "==> [2/3] Empacotando VoiceDriveMusic-iPhone.ipa (otimizado para Apple ID gratuito / Sideloadly)..."
STAGE_FREE="$OUT_DIR/stage_free"
mkdir -p "$STAGE_FREE/Payload"
cp -R "$APP_PATH" "$STAGE_FREE/Payload/VoiceDriveMusic.app"
# Em Apple ID gratuito, App Groups não são suportados e cada extensão consome 1 dos 3 App IDs semanais.
rm -rf "$STAGE_FREE/Payload/VoiceDriveMusic.app/PlugIns"
(
  cd "$STAGE_FREE"
  zip -qry "$OUT_DIR/VoiceDriveMusic-iPhone.ipa" Payload
)
rm -rf "$STAGE_FREE"

echo "==> [3/3] Empacotando VoiceDriveMusic-Full.ipa (com Share Extension para conta Developer paga)..."
STAGE_FULL="$OUT_DIR/stage_full"
mkdir -p "$STAGE_FULL/Payload"
cp -R "$APP_PATH" "$STAGE_FULL/Payload/VoiceDriveMusic.app"
(
  cd "$STAGE_FULL"
  zip -qry "$OUT_DIR/VoiceDriveMusic-Full.ipa" Payload
)
rm -rf "$STAGE_FULL"

ls -lh "$OUT_DIR"/*.ipa
echo "OK: IPAs gerados em $OUT_DIR"
