#!/bin/bash
# Create a local DMG. Only --notarize sends it to Apple.
set -euo pipefail

fail() { echo "$*" >&2; exit 1; }
root=$(cd "$(dirname "$0")/.." && pwd)
feed="$root/release/appcast.xml"
releases=https://github.com/WorldOfBasti/MaClicker/releases

mode=preview
options=(--volname MaClicker)
case ${1:-} in
    --preview) shift ;;
    --notarize)
        mode=releases
        options+=(--notarize "${2:?Specify your notarytool Keychain profile}")
        shift 2 ;;
esac
[[ $# == 1 ]] || fail "Usage: $0 [--notarize PROFILE] /path/to/MaClicker.app"
command -v create-dmg >/dev/null || fail "Run brew install create-dmg first"

app=${1%/}
[[ ${app##*/} == MaClicker.app ]] || fail "Expected MaClicker.app"
info="$app/Contents/Info.plist"
version=$(plutil -extract CFBundleShortVersionString raw "$info")
build=$(plutil -extract CFBundleVersion raw "$info")
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "Expected a version like 1.3.0"
[[ $build =~ ^[0-9]+$ ]] || fail "Expected a numeric build number"
available=$(xmllint --xpath "not(/rss/channel/item[*[local-name()='version'] >= $build
    or *[local-name()='shortVersionString'] = '$version'])" "$feed")
[[ $available == true ]] || fail "Use a new version and a higher build number than in appcast.xml"
[[ $(plutil -extract SUFeedURL raw "$info") == "$releases/latest/download/appcast.xml" ]] \
    || fail "Unexpected Sparkle feed"

# Only package Developer ID exports signed by the original team.
codesign --verify --deep --strict -R='anchor apple generic
    and identifier "com.worldofbasti.maclicker"
    and certificate leaf[subject.OU] = "S5XDVPQ9J6"
    and certificate leaf[field.1.2.840.113635.100.6.1.13] exists' "$app"

if [[ -z ${SPARKLE_BIN:-} ]]; then
    bins=("$HOME"/Library/Developer/Xcode/DerivedData/MaClicker-*/SourcePackages/artifacts/sparkle/Sparkle/bin)
    [[ ${#bins[@]} == 1 ]] || fail "Set SPARKLE_BIN to the Sparkle tools directory for this build"
    SPARKLE_BIN=${bins[0]}
fi
[[ -x "$SPARKLE_BIN/generate_appcast" ]] || fail "Build MaClicker in Xcode first or set SPARKLE_BIN"

buildDir="$root/build/$mode"
out="$buildDir/$version"
[[ ! -e "$out" ]] || fail "Move the existing folder before repackaging: $out"
mkdir -p "$buildDir"
work=$(mktemp -d "$buildDir/.prepare.XXXXXX")
trap 'rm -rf "$work"' EXIT

files="$work/files"
dmg="$files/MaClicker.dmg"
mkdir "$files"
cp "$feed" "$files/appcast.xml"
cp "$root/release/notes/$version.html" "$files/MaClicker.html"
ditto "$app" "$work/image/MaClicker.app"

# Match the app's certificate even when a renewed one has the same name.
codesign -d --extract-certificates="$work/cert" "$app"
identity=$(shasum -a 1 "$work/cert0" | awk '{print $1}')
create-dmg "${options[@]}" --codesign "$identity" --hdiutil-quiet \
    --volicon "$app/Contents/Resources/AppIcon.icns" --window-size 540 310 --icon-size 112 \
    --icon MaClicker.app 140 120 --hide-extension MaClicker.app --app-drop-link 400 120 \
    "$dmg" "$work/image"
if [[ $mode == releases ]]; then
    xcrun stapler validate "$dmg"
fi

# Sparkle must sign the final bytes, after any notarization ticket has been stapled.
download="$releases/download/$version/"
"$SPARKLE_BIN/generate_appcast" --download-url-prefix "$download" \
    --embed-release-notes --maximum-versions 0 --maximum-deltas 0 "$files"
rm "$files/MaClicker.html"

item="/rss/channel/item[*[local-name()='version']='$build']"
url="${download}MaClicker.dmg"
size=$(stat -f %z "$dmg")
valid=$(xmllint --xpath "boolean($item/enclosure[@url='$url' and @length='$size'
    and @*[local-name()='edSignature']!=''])" "$files/appcast.xml")
[[ $valid == true ]] || fail "Missing signature or incorrect GitHub download"
mv "$files" "$out"
if [[ $mode == releases ]]; then
    cp "$out/appcast.xml" "$feed"
fi
echo "Prepared $mode for tag $version in $out"
