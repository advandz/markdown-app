#!/bin/zsh
#
#  build-app.sh
#  Markdown
#
#  Copyright © 2026 Advandz Technologies, LLC.
#

# Builds "Markdown.app", with its QuickLook preview extension, as a universal (Apple silicon + Intel)
# binary signed ad hoc, packs build/Markdown-<version>.dmg and signs the DMG for the updater.
#
#   ./build-app.sh                     release build
#   ./build-app.sh debug               debug build
#   ./build-app.sh release --open      also opens the app
#   ./build-app.sh release --install   also installs it to ~/Applications and registers QuickLook
set -euo pipefail
cd "$(dirname "$0")"
CONFIG="${1:-release}"
APP="build/Markdown.app"
APPEX="$APP/Contents/PlugIns/MarkdownQuickLook.appex"

# One build per architecture, merged with lipo. Each gets its own scratch folder: sharing one
# corrupts incremental builds.
APP_SLICES=()
EXTENSION_SLICES=()
for ARCH in arm64 x86_64; do
  ARGS=(-c "$CONFIG" --triple "$ARCH-apple-macosx26.0" --scratch-path ".build/$ARCH")
  swift build "${ARGS[@]}"
  BIN="$(swift build "${ARGS[@]}" --show-bin-path)"
  APP_SLICES+=("$BIN/Markdown")
  EXTENSION_SLICES+=("$BIN/MarkdownQuickLook")
done

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APPEX/Contents/MacOS" "$APPEX/Contents/Resources"
lipo -create "${APP_SLICES[@]}" -output "$APP/Contents/MacOS/Markdown"
lipo -create "${EXTENSION_SLICES[@]}" -output "$APPEX/Contents/MacOS/MarkdownQuickLook"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/QuickLook/Info.plist "$APPEX/Contents/Info.plist"

# App icon: Resources/AppIcon.icon is an Icon Composer document (Liquid Glass, with Default, Dark,
# Clear and Tinted appearances). actool compiles it into Assets.car plus a fallback AppIcon.icns.
# Absolute paths, because actool's helper daemon resolves paths against its own working directory.
if xcrun --find actool >/dev/null 2>&1; then
  ICON_TMP="$(mktemp -d)"
  xcrun actool "$PWD/Resources/AppIcon.icon" --compile "$PWD/$APP/Contents/Resources" \
    --platform macosx --target-device mac \
    --minimum-deployment-target "$(/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" Resources/Info.plist)" \
    --app-icon AppIcon --include-all-app-icons \
    --output-partial-info-plist "$ICON_TMP/partial.plist" --errors --warnings >/dev/null \
    || echo "actool failed; building without an icon" >&2
  rm -rf "$ICON_TMP"
fi

# Localizations: compile the String Catalogs into <lang>.lproj folders and declare every language,
# so macOS (and the standard menus) offer it. Scripts/update-strings.sh refreshes the catalog.
localize() {  # bundle catalog…
  local bundle="$1"; shift
  for catalog in "$@"; do
    xcrun xcstringstool compile "$catalog" --output-directory "$bundle/Contents/Resources"
  done
  /usr/libexec/PlistBuddy -c "Add :CFBundleLocalizations array" "$bundle/Contents/Info.plist"
  for dir in "$bundle"/Contents/Resources/*.lproj; do
    /usr/libexec/PlistBuddy -c "Add :CFBundleLocalizations: string $(basename "$dir" .lproj)" "$bundle/Contents/Info.plist"
  done
}
localize "$APP" Resources/Localizable.xcstrings Resources/InfoPlist.xcstrings
localize "$APPEX" Resources/QuickLook/InfoPlist.xcstrings

# The extension first, sandboxed as QuickLook requires; then the app around it. The app itself isn't
# sandboxed: it reads images next to documents anywhere on disk. SIGN_IDENTITY picks a Developer ID;
# the default "-" signs ad hoc. Hardened runtime either way.
codesign --force --sign "${SIGN_IDENTITY:--}" --options runtime \
  --entitlements Resources/QuickLook/QuickLook.entitlements "$APPEX"
codesign --force --sign "${SIGN_IDENTITY:--}" --options runtime "$APP"
codesign --verify --strict "$APP"
# Keep Launch Services from registering this build copy as a second app.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister \
  -u "$APP" >/dev/null 2>&1 || true
echo "Built $APP ($(lipo -archs "$APP/Contents/MacOS/Markdown"))"

# Disk image for a GitHub release: the app plus a shortcut to /Applications to drag it onto.
VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Resources/Info.plist)"
DMG="build/Markdown-$VERSION.dmg"
STAGE="$(mktemp -d)"
ditto "$APP" "$STAGE/Markdown.app"
ln -s /Applications "$STAGE/Applications"
rm -f "$DMG" "$DMG.sig"
hdiutil create -volname "Markdown $VERSION" -srcfolder "$STAGE" -fs HFS+ -format UDZO -ov "$DMG" >/dev/null
rm -rf "$STAGE"
echo "Packed $DMG"

# Sign the image for the in-app updater, which only installs images signed with this key.
# The private key lives outside the repository; see Scripts/sign-update.swift.
if [[ -f "${MARKDOWN_SIGNING_KEY:-$HOME/.com.advandz.markdown/update-signing.key}" ]]; then
  swift Scripts/sign-update.swift sign "$DMG" "$VERSION"
else
  echo "No update signing key: $DMG.sig not created. The updater won't install a release without it." >&2
fi

case "${2:-}" in
  --open)
    open "$APP"
    ;;
  --install)
    # QuickLook only uses extensions of installed apps, so install a copy and register it.
    DEST="$HOME/Applications/Markdown.app"
    # Quit only the copy being replaced; other copies (say, in /Applications) keep running.
    pkill -f "^$DEST/Contents/MacOS/Markdown( |\$)" 2>/dev/null || true
    mkdir -p "$HOME/Applications"
    rm -rf "$DEST"
    ditto "$APP" "$DEST"
    /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f -R "$DEST"
    for extension in "$DEST"/Contents/PlugIns/*.appex; do pluginkit -a "$extension"; done
    pluginkit -e use -i com.advandz.markdown.quicklook || true
    qlmanage -r >/dev/null 2>&1 || true
    qlmanage -r cache >/dev/null 2>&1 || true
    echo "Installed $DEST and registered its QuickLook extension"
    ;;
esac
exit 0
