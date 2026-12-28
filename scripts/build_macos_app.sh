#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
APP_NAME="MargoTint"
BUNDLE_ID="com.crispvanelabs.margotint.macos"
VERSION="0.1.0"
BUILD_NUMBER="1"
DIST_DIR="${ROOT_DIR}/dist/macos"
APP_BUNDLE="${DIST_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"
ENTITLEMENTS_FILE="${ROOT_DIR}/MargoTint.entitlements"
SIGN_IDENTITY="${MARGOTINT_SIGN_IDENTITY:--}"

cd "${ROOT_DIR}"

echo "[1/5] Building Release binary via SwiftPM..."
swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"
EXECUTABLE_PATH="${BIN_DIR}/${APP_NAME}"
RESOURCE_BUNDLE_PATH="${BIN_DIR}/MargoTintMacOS_MargoTintApp.bundle"

if [[ ! -f "${EXECUTABLE_PATH}" ]]; then
  echo "Error: Release executable not found at ${EXECUTABLE_PATH}" >&2
  exit 1
fi

if [[ ! -d "${RESOURCE_BUNDLE_PATH}" ]]; then
  echo "Error: SwiftPM resource bundle not found at ${RESOURCE_BUNDLE_PATH}" >&2
  exit 1
fi

echo "[2/5] Assembling ${APP_BUNDLE}..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

cp "${EXECUTABLE_PATH}" "${MACOS_DIR}/${APP_NAME}"
chmod +x "${MACOS_DIR}/${APP_NAME}"
cp -R "${RESOURCE_BUNDLE_PATH}" "${RESOURCES_DIR}/MargoTintMacOS_MargoTintApp.bundle"

echo "[3/5] Generating zero-EXIF monochrome AppIcon.icns..."
python3 "${ROOT_DIR}/scripts/generate_icon.py" "${RESOURCES_DIR}/AppIcon.icns"

echo "[4/5] Writing Contents/Info.plist..."
cat > "${CONTENTS_DIR}/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>en</string>
	<key>CFBundleDisplayName</key>
	<string>${APP_NAME}</string>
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
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>${VERSION}</string>
	<key>CFBundleVersion</key>
	<string>${BUILD_NUMBER}</string>
	<key>LSApplicationCategoryType</key>
	<string>public.app-category.video</string>
	<key>LSMinimumSystemVersion</key>
	<string>14.0</string>
	<key>NSHighResolutionCapable</key>
	<true/>
	<key>NSPrincipalClass</key>
	<string>NSApplication</string>
</dict>
</plist>
EOF

echo "[5/5] Code-signing with App Sandbox entitlements (${SIGN_IDENTITY})..."
SIGN_ARGS=(--force --deep --options runtime --entitlements "${ENTITLEMENTS_FILE}" --sign "${SIGN_IDENTITY}")
if [[ "${SIGN_IDENTITY}" != "-" ]]; then
  SIGN_ARGS+=(--timestamp)
fi
codesign "${SIGN_ARGS[@]}" "${APP_BUNDLE}"
codesign --verify --deep --strict --verbose=2 "${APP_BUNDLE}"
codesign -d --entitlements - --xml "${APP_BUNDLE}"

echo "Release bundle ready: ${APP_BUNDLE}"
