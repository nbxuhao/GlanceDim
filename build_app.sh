#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="GlanceDim"
APP_VERSION="${APP_VERSION:-1.0.0}"
APP_BUILD="${APP_BUILD:-1}"
BUILD_DIR="${PROJECT_DIR}/build"
APP_BUNDLE="${BUILD_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

echo "==> Building ${APP_NAME} (release)..."
cd "${PROJECT_DIR}"
swift build -c release ${SWIFT_BUILD_FLAGS:-}

BIN_PATH="$(swift build -c release ${SWIFT_BUILD_FLAGS:-} --show-bin-path)/${APP_NAME}"
if [[ ! -f "${BIN_PATH}" ]]; then
    echo "Error: compiled binary not found at ${BIN_PATH}" >&2
    exit 1
fi

echo "==> Assembling ${APP_BUNDLE}..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"
cp "${BIN_PATH}" "${MACOS_DIR}/${APP_NAME}"
chmod +x "${MACOS_DIR}/${APP_NAME}"

HAS_ASSETS_CAR=0
if [[ -d "${PROJECT_DIR}/Resources/AppIcon.icon" ]] && xcrun --find actool >/dev/null 2>&1; then
    echo "==> Compiling adaptive AppIcon.icon..."
    ICON_PLIST_TMP="$(mktemp -t glancedim_icon_plist.XXXXXX)"
    if xcrun actool "${PROJECT_DIR}/Resources/AppIcon.icon" \
        --compile "${RESOURCES_DIR}" \
        --platform macosx \
        --minimum-deployment-target 14.0 \
        --app-icon AppIcon \
        --output-partial-info-plist "${ICON_PLIST_TMP}" >/dev/null; then
        rm -f "${ICON_PLIST_TMP}"
        if [[ -f "${RESOURCES_DIR}/Assets.car" ]]; then
            HAS_ASSETS_CAR=1
        fi
    else
        rm -f "${ICON_PLIST_TMP}"
        echo "Warning: actool failed; falling back to prebuilt AppIcon.icns" >&2
    fi
fi

# Always prefer the full-resolution AppIcon.icns (all 10 macOS sizes) for legacy fallback
if [[ -f "${PROJECT_DIR}/Resources/AppIcon.icns" ]]; then
    cp "${PROJECT_DIR}/Resources/AppIcon.icns" "${RESOURCES_DIR}/AppIcon.icns"
fi

for icon_png in AppIcon.png AppIcon-Dark.png; do
    if [[ -f "${PROJECT_DIR}/Resources/${icon_png}" ]]; then
        cp "${PROJECT_DIR}/Resources/${icon_png}" "${RESOURCES_DIR}/${icon_png}"
    fi
done

for lproj in en.lproj zh-Hans.lproj; do
    if [[ -d "${PROJECT_DIR}/Resources/${lproj}" ]]; then
        cp -R "${PROJECT_DIR}/Resources/${lproj}" "${RESOURCES_DIR}/${lproj}"
    fi
done

ICON_NAME_PLIST=""
if [[ "${HAS_ASSETS_CAR}" == "1" ]]; then
    ICON_NAME_PLIST=$'    <key>CFBundleIconName</key>\n    <string>AppIcon</string>'
fi

cat > "${CONTENTS_DIR}/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleLocalizations</key>
    <array>
        <string>en</string>
        <string>zh-Hans</string>
    </array>
    <key>CFBundleIdentifier</key>
    <string>io.github.nbxuhao.GlanceDim</string>
    <key>CFBundleName</key>
    <string>GlanceDim</string>
    <key>CFBundleDisplayName</key>
    <string>GlanceDim</string>
    <key>CFBundleExecutable</key>
    <string>GlanceDim</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
${ICON_NAME_PLIST}
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${APP_VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${APP_BUILD}</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSCameraUsageDescription</key>
    <string>GlanceDim uses the camera locally on-device to detect whether you are facing the display and to recognize sleep gestures. No video or images are ever recorded or uploaded.</string>
</dict>
</plist>
EOF

echo "==> Signing ${APP_BUNDLE} (ad-hoc)..."
codesign --force --deep --sign - "${APP_BUNDLE}"
touch "${APP_BUNDLE}"

echo "==> Done! Built app at:"
echo "    ${APP_BUNDLE}"
