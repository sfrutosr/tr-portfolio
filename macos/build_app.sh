#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"

APP_NAME="TR Portfolio"
EXECUTABLE_NAME="TRPortfolioApp"
BUNDLE_ID="es.sergiofrutos.tr-portfolio"
VERSION="1.6.0"
BUILD_NUMBER="11"

BUILD_DIR="build"
APP_BUNDLE="${BUILD_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

echo "==> Compilando ${APP_NAME} v${VERSION} en modo release..."
swift build -c release

BIN_DIR="$(swift build -c release --show-bin-path)"
BIN_PATH="${BIN_DIR}/${EXECUTABLE_NAME}"

if [[ ! -f "${BIN_PATH}" ]]; then
  echo "Error: no se encontró el binario compilado en ${BIN_PATH}" >&2
  exit 1
fi

echo "==> Empaquetando ${APP_BUNDLE}..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

cp "${BIN_PATH}" "${MACOS_DIR}/${EXECUTABLE_NAME}"
chmod +x "${MACOS_DIR}/${EXECUTABLE_NAME}"

if [[ -f "Resources/AppIcon.icns" ]]; then
  cp "Resources/AppIcon.icns" "${RESOURCES_DIR}/AppIcon.icns"
fi

cat > "${CONTENTS_DIR}/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>es</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleExecutable</key>
    <string>${EXECUTABLE_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.finance</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
PLIST

# Firma ad-hoc local para que macOS permita abrir el bundle directamente
if command -v codesign >/dev/null 2>&1; then
  echo "==> Aplicando firma ad-hoc local..."
  codesign --force --deep --sign - "${APP_BUNDLE}"
fi

# Refrescar timestamp del bundle para que Finder actualice el icono al instante
touch "${APP_BUNDLE}"

ZIP_PATH="${BUILD_DIR}/TR-Portfolio-v${VERSION}-macOS.zip"
rm -f "${ZIP_PATH}"
if command -v ditto >/dev/null 2>&1; then
  echo "==> Creando archivo ZIP para GitHub Releases..."
  ditto -c -k --sequesterRsrc --keepParent "${APP_BUNDLE}" "${ZIP_PATH}"
fi

echo ""
echo "Listo:"
echo "  App bundle: $(pwd)/${APP_BUNDLE}"
if [[ -f "${ZIP_PATH}" ]]; then
  echo "  ZIP release: $(pwd)/${ZIP_PATH}"
fi
echo ""
echo "Puedes arrastrar «${APP_NAME}.app» a /Applications o abrirla con:"
echo "  open \"${APP_BUNDLE}\""
