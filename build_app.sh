#!/usr/bin/env bash
set -euo pipefail

APP_NAME="DynamicNotchClock"
BUNDLE_ID="com.dynamicnotchclock.app"
VERSION="1.0.0"
BUILD_NUMBER="1"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIST_DIR="${SCRIPT_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/${APP_NAME}.app"
ICON_SRC="${SCRIPT_DIR}/Resources/AppIcon.png"

ARCH="x86_64"
UNIVERSAL=false

for arg in "$@"; do
    case "$arg" in
        --arm64)
            ARCH="arm64"
            ;;
        --x86_64)
            ARCH="x86_64"
            ;;
        --universal)
            UNIVERSAL=true
            ;;
        --help|-h)
            echo "Usage: ./build_app.sh [--x86_64 | --arm64 | --universal]"
            echo "Default: builds a native Intel x86_64 release .app bundle."
            exit 0
            ;;
    esac
done

echo "Building ${APP_NAME}..."
cd "${SCRIPT_DIR}"

if [ "${UNIVERSAL}" = true ]; then
    echo "Compiling Universal binary (x86_64 + arm64)..."
    swift build -c release --arch x86_64 --arch arm64
    BIN_PATH="$(swift build -c release --arch x86_64 --arch arm64 --show-bin-path)/${APP_NAME}"
else
    echo "Compiling Release binary for ${ARCH}..."
    swift build -c release --arch "${ARCH}"
    BIN_PATH="$(swift build -c release --arch "${ARCH}" --show-bin-path)/${APP_NAME}"
fi

if [ ! -f "${BIN_PATH}" ]; then
    echo "Error: Compiled binary not found at ${BIN_PATH}"
    exit 1
fi

echo "Assembling ${APP_BUNDLE}..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${APP_BUNDLE}/Contents/MacOS"
mkdir -p "${APP_BUNDLE}/Contents/Resources"

cp "${BIN_PATH}" "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"
chmod +x "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"

# Generate native macOS multi-resolution AppIcon.icns from Resources/AppIcon.png
if [ -f "${ICON_SRC}" ] && command -v sips >/dev/null 2>&1 && command -v iconutil >/dev/null 2>&1; then
    echo "Generating AppIcon.icns..."
    ICONSET_DIR="$(mktemp -d)/AppIcon.iconset"
    mkdir -p "${ICONSET_DIR}"
    sips -z 16 16     "${ICON_SRC}" --out "${ICONSET_DIR}/icon_16x16.png"      >/dev/null
    sips -z 32 32     "${ICON_SRC}" --out "${ICONSET_DIR}/icon_16x16@2x.png"   >/dev/null
    sips -z 32 32     "${ICON_SRC}" --out "${ICONSET_DIR}/icon_32x32.png"      >/dev/null
    sips -z 64 64     "${ICON_SRC}" --out "${ICONSET_DIR}/icon_32x32@2x.png"   >/dev/null
    sips -z 128 128   "${ICON_SRC}" --out "${ICONSET_DIR}/icon_128x128.png"    >/dev/null
    sips -z 256 256   "${ICON_SRC}" --out "${ICONSET_DIR}/icon_128x128@2x.png" >/dev/null
    sips -z 256 256   "${ICON_SRC}" --out "${ICONSET_DIR}/icon_256x256.png"    >/dev/null
    sips -z 512 512   "${ICON_SRC}" --out "${ICONSET_DIR}/icon_256x256@2x.png" >/dev/null
    sips -z 512 512   "${ICON_SRC}" --out "${ICONSET_DIR}/icon_512x512.png"    >/dev/null
    sips -z 1024 1024 "${ICON_SRC}" --out "${ICONSET_DIR}/icon_512x512@2x.png" >/dev/null
    iconutil -c icns "${ICONSET_DIR}" -o "${APP_BUNDLE}/Contents/Resources/AppIcon.icns"
    rm -rf "$(dirname "${ICONSET_DIR}")"
fi

cat > "${APP_BUNDLE}/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>
    <string>Dynamic Notch Clock</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
    <key>NSBluetoothAlwaysUsageDescription</key>
    <string>Dynamic Notch Clock uses Bluetooth status to show native connect and disconnect notifications for your headphones and accessories.</string>
    <key>NSBluetoothPeripheralUsageDescription</key>
    <string>Dynamic Notch Clock uses Bluetooth status to show native connect and disconnect notifications for your headphones and accessories.</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

# Ad-hoc sign so macOS Gatekeeper/Launch Services treats the bundle cleanly on Intel & Hackintosh
if command -v codesign >/dev/null 2>&1; then
    echo "Applying ad-hoc code signature..."
    codesign --force --deep --sign - "${APP_BUNDLE}" || true
fi

# Refresh Finder icon metadata timestamp
touch "${APP_BUNDLE}"

echo ""
echo "Build complete: ${APP_BUNDLE}"
echo "To launch: open \"${APP_BUNDLE}\""
echo "To install: cp -R \"${APP_BUNDLE}\" /Applications/"
