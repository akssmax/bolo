#!/bin/bash
# Builds a signed Release of Bolo and packages it as dist/Bolo-<version>.dmg with a Sparkle
# appcast entry. No Apple Developer account: signs with the self-signed "Bolo Self-Signed"
# identity (scripts/make-signing-cert.sh) and does not notarise. Uploads nothing.
#
#   app/scripts/release.sh [version]          # version defaults to MARKETING_VERSION in project.yml
#
# Environment overrides (mainly for testing updates locally):
#   APPCAST_URL    SUFeedURL baked into the app   (default: BOLO_APPCAST_URL from project.yml)
#   FINDER_LAYOUT  1 = script Finder to lay out the DMG window (opens a Finder window)
#   DOWNLOAD_BASE  where the DMGs will be hosted  (default: https://github.com/akssmax/bolo/releases/download)
#                  the enclosure URL is $DOWNLOAD_BASE/v<version>/Bolo-<version>.dmg,
#                  or $DOWNLOAD_BASE/Bolo-<version>.dmg when FLAT_DOWNLOADS=1
#   DIST           output folder                   (default: <repo>/dist)
#   SKIP_LAYOUT=1  don't ask Finder to arrange the DMG window
#   RELEASE_NOTES  an HTML fragment file, shown by Sparkle's update window (<description>)
#
# The new item is added to $DIST/appcast.xml if it exists, newest first: copy the published
# appcast (site/public/appcast.xml) there first so older versions stay listed.
set -euo pipefail

APP_DIR="$(cd "$(dirname "$0")/.." && pwd)"
REPO="$(cd "$APP_DIR/.." && pwd)"
DIST="${DIST:-$REPO/dist}"
IDENTITY="Bolo Self-Signed"
DOWNLOAD_BASE="${DOWNLOAD_BASE:-https://github.com/akssmax/bolo/releases/download}"
BRAND="$REPO/brand"

VERSION="${1:-$(sed -n 's/^ *MARKETING_VERSION: *"\{0,1\}\([^"]*\)"\{0,1\}$/\1/p' "$APP_DIR/project.yml" | head -1)}"
[[ "$VERSION" =~ ^[0-9]+(\.[0-9]+){1,3}$ ]] || { echo "Bad version: $VERSION"; exit 1; }
DEFAULT_FEED=$(sed -n 's/^ *BOLO_APPCAST_URL: *"\(.*\)"$/\1/p' "$APP_DIR/project.yml" | head -1)
APPCAST_URL="${APPCAST_URL:-$DEFAULT_FEED}"

step() { printf '\n\033[1m▸ %s\033[0m\n' "$*"; }

# --- Tools -------------------------------------------------------------------------------
step "Bolo $VERSION"
security find-certificate -c "$IDENTITY" >/dev/null 2>&1 || "$APP_DIR/scripts/make-signing-cert.sh"

BUILD="$DIST/build"
PACKAGES="$APP_DIR/build/SourcePackages"   # shared with Debug builds, so packages download once
mkdir -p "$DIST"

# --- Build -------------------------------------------------------------------------------
step "Building Release (hardened runtime, signed with \"$IDENTITY\")"
xcodebuild -project "$APP_DIR/Bolo.xcodeproj" -scheme Bolo -configuration Release \
    -derivedDataPath "$BUILD" -clonedSourcePackagesDirPath "$PACKAGES" \
    MARKETING_VERSION="$VERSION" CURRENT_PROJECT_VERSION="$VERSION" \
    BOLO_APPCAST_URL="$APPCAST_URL" \
    build -quiet
BUILT="$BUILD/Build/Products/Release/Bolo.app"

STAGE="$DIST/stage-$VERSION"
rm -rf "$STAGE"; mkdir -p "$STAGE"
ditto "$BUILT" "$STAGE/Bolo.app"
APP="$STAGE/Bolo.app"

# --- Sign --------------------------------------------------------------------------------
step "Signing Sparkle's helpers and the app, inside out"
# Sparkle ships its helpers ad-hoc signed; sign them with our identity and the hardened runtime
# (Sparkle docs: "Code signing" for apps distributed outside the App Store).
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework"
sign() { codesign --force --sign "$IDENTITY" --options runtime --timestamp=none "$@"; }
for helper in "$SPARKLE/Versions/B/XPCServices/Installer.xpc" "$SPARKLE/Versions/B/XPCServices/Downloader.xpc" \
              "$SPARKLE/Versions/B/Autoupdate" "$SPARKLE/Versions/B/Updater.app"; do
    [ -e "$helper" ] && sign "$helper"
done
sign "$SPARKLE"
sign --preserve-metadata=entitlements,requirements,flags "$APP"

step "Verifying"
codesign --verify --deep --strict --verbose=1 "$APP"
codesign -d -r- "$APP" 2>&1 | grep designated
codesign -dvv "$APP" 2>&1 | grep -E "^(Authority|Identifier|CodeDirectory)"
codesign -d --entitlements - --xml "$APP" 2>/dev/null | plutil -p - | sed 's/^/  /'
/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" -c "Print CFBundleVersion" -c "Print SUFeedURL" "$APP/Contents/Info.plist" | paste -sd' ' - | sed 's/^/  version, build, feed: /'
echo "  Gatekeeper (expected to reject: not notarised):"
spctl --assess --type execute -vv "$APP" 2>&1 | sed 's/^/    /' || true

# A signed, hardened build must still load Apple Speech and Parakeet (CoreML).
SAY="$DIST/selftest.wav"
say -o "$SAY" --file-format=WAVE --data-format=LEF32@16000 "Let's move tomorrow's meeting to four in the afternoon."
BOLO_SELFTEST="$SAY" "$APP/Contents/MacOS/Bolo" 2>/dev/null | grep SELFTEST | sed 's/^/  /'
rm -f "$SAY"

# --- DMG ---------------------------------------------------------------------------------
step "Making the DMG"
DMG="$DIST/Bolo-$VERSION.dmg"
RW="$DIST/rw-$VERSION.dmg"
VOL="Bolo $VERSION"
rm -f "$DMG" "$RW"
mkdir -p "$STAGE/.background"
cp "$BRAND/extras/dmg-background.tiff" "$STAGE/.background/background.tiff"
ln -s /Applications "$STAGE/Applications"

hdiutil create -quiet -volname "$VOL" -srcfolder "$STAGE" -fs HFS+ -format UDRW -size 300m "$RW"
MOUNT=$(hdiutil attach -nobrowse -readwrite -noverify -noautoopen "$RW" | awk -F'\t' '/\/Volumes\//{print $NF}')

# The Finder layout opens a Finder window on the DMG, so it's opt-in: FINDER_LAYOUT=1.
# Without it the DMG still has the background file and the Applications link, in a plain window.
if [ "${FINDER_LAYOUT:-0}" = 1 ] && [ "${SKIP_LAYOUT:-0}" != 1 ]; then
    # 660×400 window, 128 pt icons, Bolo at (165, 206) and Applications at (495, 206)
    # (brand/README.md). Needs Finder; skipped with a note if Finder can't be scripted.
    if osascript <<APPLESCRIPT 2>/dev/null
with timeout of 30 seconds
tell application "Finder"
    tell disk "$VOL"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set the bounds of container window to {200, 120, 860, 520}
        set opts to the icon view options of container window
        set arrangement of opts to not arranged
        set icon size of opts to 128
        set background picture of opts to file ".background:background.tiff"
        set position of item "Bolo.app" of container window to {165, 206}
        set position of item "Applications" of container window to {495, 206}
        update without registering applications
        delay 1
        close
    end tell
end tell
end timeout
APPLESCRIPT
    then echo "  Finder layout set."
    else echo "  ⚠ Finder layout skipped (Finder not scriptable here). The DMG still works; it opens in a plain window."
    fi
fi
# Custom volume icon: the icon file plus the "has custom icon" Finder flag on the volume root.
# Done after the Finder layout, which removes it.
cp "$BRAND/AppIcon.icns" "$MOUNT/.VolumeIcon.icns"
SetFile -a C "$MOUNT" 2>/dev/null || xattr -wx com.apple.FinderInfo "0000000000000000040000000000000000000000000000000000000000000000" "$MOUNT"
chflags hidden "$MOUNT/.background" "$MOUNT/.VolumeIcon.icns" 2>/dev/null || true
rm -rf "$MOUNT/.fseventsd" "$MOUNT/.Trashes"
sync
hdiutil detach -quiet "$MOUNT" || hdiutil detach -force -quiet "$MOUNT"
hdiutil convert -quiet "$RW" -format UDZO -imagekey zlib-level=9 -o "$DMG"
rm -f "$RW"
rm -rf "$STAGE"
# Bolo.dmg: the same file under a fixed name, for releases/latest/download/Bolo.dmg.
cp -f "$DMG" "$DIST/Bolo.dmg"

# --- Sparkle -----------------------------------------------------------------------------
step "Signing the update and writing the appcast"
SPARKLE_BIN="$PACKAGES/artifacts/sparkle/Sparkle/bin"
SIG=$("$SPARKLE_BIN/sign_update" --account bolo "$DMG")   # sparkle:edSignature="…" length="…"
if [ "${FLAT_DOWNLOADS:-0}" = 1 ]; then URL="$DOWNLOAD_BASE/Bolo-$VERSION.dmg"; else URL="$DOWNLOAD_BASE/v$VERSION/Bolo-$VERSION.dmg"; fi
# generate_appcast would rewrite every enclosure with one URL prefix; GitHub release URLs
# differ per version, so the item is added here instead, newest first.
python3 - "$DIST/appcast.xml" "$VERSION" "$URL" "$SIG" "${RELEASE_NOTES:-}" <<'PY'
import sys, re, os, email.utils
path, version, url, sig, notes_file = sys.argv[1:]
notes = ""
if notes_file:
    body = open(notes_file).read().strip().replace("]]>", "]]&gt;")
    notes = f"      <description><![CDATA[\n{body}\n      ]]></description>\n"
item = f"""    <item>
      <title>Bolo {version}</title>
{notes}      <pubDate>{email.utils.formatdate(localtime=False)}</pubDate>
      <sparkle:version>{version}</sparkle:version>
      <sparkle:shortVersionString>{version}</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>26.0</sparkle:minimumSystemVersion>
      <enclosure url="{url}" {sig} type="application/octet-stream"/>
    </item>
"""
if os.path.exists(path):
    xml = open(path).read()
    xml = re.sub(r"    <item>\s*<title>Bolo " + re.escape(version) + r"</title>.*?</item>\n", "", xml, flags=re.S)
    xml = xml.replace("    <item>", item + "    <item>", 1) if "<item>" in xml else xml.replace("  </channel>", item + "  </channel>")
else:
    xml = f"""<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>Bolo</title>
{item}  </channel>
</rss>
"""
open(path, "w").write(xml)
PY
echo "  $DIST/appcast.xml → $URL"

# --- Summary -----------------------------------------------------------------------------
step "Done"
SIZE=$(du -h "$DMG" | cut -f1)
SHA=$(shasum -a 256 "$DMG" | cut -d' ' -f1)
echo "  $DMG"
echo "  size   $SIZE"
echo "  sha256 $SHA"
echo "  Not notarised: first launch needs System Settings › Privacy & Security › Open Anyway (docs/INSTALL.md)."
