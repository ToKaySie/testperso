#!/usr/bin/env bash
# Construit une version non signée de TestPerso.ipa (Release, arm64) à installer via SideStore.
#
# Usage :
#   bash scripts/build_ipa.sh
#   VERSION=1.0.1 BUILD_NUMBER=2 bash scripts/build_ipa.sh
#
# Prérequis : macOS avec Xcode installé (xcodebuild disponible).

set -euo pipefail

APP_NAME="TestPerso"
SCHEME="TestPerso"
CONFIGURATION="${CONFIGURATION:-Release}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_PATH="$ROOT_DIR/app/$APP_NAME.xcodeproj"
BUILD_DIR="$ROOT_DIR/build"
DERIVED_DATA="$BUILD_DIR/DerivedData"
STAGING_DIR="$BUILD_DIR/ipa-staging"
DIST_DIR="$ROOT_DIR/dist"
IPA_PATH="$DIST_DIR/$APP_NAME.ipa"

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "ERREUR : xcodebuild est introuvable. Ce script doit tourner sur macOS avec Xcode installe." >&2
  exit 1
fi

if [[ ! -d "$PROJECT_PATH" ]]; then
  echo "ERREUR : projet introuvable : $PROJECT_PATH" >&2
  exit 1
fi

echo "==> Nettoyage"
rm -rf "$DERIVED_DATA" "$STAGING_DIR"
mkdir -p "$BUILD_DIR" "$DIST_DIR"
rm -f "$IPA_PATH"

# Tableau toujours non vide (compatibilite bash 3.2 de macOS avec set -u).
BUILD_SETTINGS=(
  "CODE_SIGNING_ALLOWED=NO"
  "CODE_SIGNING_REQUIRED=NO"
  "CODE_SIGN_IDENTITY="
)
if [[ -n "${VERSION:-}" ]]; then
  BUILD_SETTINGS+=("MARKETING_VERSION=$VERSION")
fi
if [[ -n "${BUILD_NUMBER:-}" ]]; then
  BUILD_SETTINGS+=("CURRENT_PROJECT_VERSION=$BUILD_NUMBER")
fi

echo "==> Build de $APP_NAME ($CONFIGURATION, iphoneos, non signe)"
xcodebuild \
  -project "$PROJECT_PATH" \
  -scheme "$SCHEME" \
  -configuration "$CONFIGURATION" \
  -sdk iphoneos \
  -destination "generic/platform=iOS" \
  -derivedDataPath "$DERIVED_DATA" \
  "${BUILD_SETTINGS[@]}" \
  build

APP_PATH="$DERIVED_DATA/Build/Products/$CONFIGURATION-iphoneos/$APP_NAME.app"
BINARY_PATH="$APP_PATH/$APP_NAME"
PLIST_PATH="$APP_PATH/Info.plist"

if [[ ! -d "$APP_PATH" || ! -f "$BINARY_PATH" ]]; then
  echo "ERREUR : bundle introuvable apres le build ($APP_PATH)." >&2
  exit 1
fi

echo "==> Verification du binaire"
lipo -info "$BINARY_PATH"

if ! /usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$PLIST_PATH" >/dev/null 2>&1; then
  echo "ERREUR : Info.plist invalide dans le bundle." >&2
  exit 1
fi

echo "==> Packaging de l'IPA"
mkdir -p "$STAGING_DIR/Payload"
cp -R "$APP_PATH" "$STAGING_DIR/Payload/"
(
  cd "$STAGING_DIR"
  zip -qry "$IPA_PATH" Payload
)

if [[ ! -f "$IPA_PATH" ]]; then
  echo "ERREUR : creation de l'IPA impossible." >&2
  exit 1
fi

BUNDLE_ID="$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$PLIST_PATH")"
SHORT_VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$PLIST_PATH")"
BUILD_VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$PLIST_PATH")"

echo
echo "IPA genere : $IPA_PATH"
echo "  Bundle ID : $BUNDLE_ID"
echo "  Version   : $SHORT_VERSION ($BUILD_VERSION)"
echo "  Taille    : $(du -h "$IPA_PATH" | cut -f1)"
echo
echo "Etape suivante :"
echo "  1. Transferer l'IPA sur l'iPhone (Fichiers / AirDrop / serveur local)."
echo "  2. Connecter LocalDevVPN et le Wi-Fi."
echo "  3. SideStore > My Apps > + > choisir $APP_NAME.ipa."
