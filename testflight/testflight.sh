#!/bin/bash
# Archives the Xcode project in the current folder and uploads it to TestFlight.
#
#   testflight.sh [--dry-run] [--scheme NAME] [--project FILE] [--platform ios|macos|tvos|visionos]
#
#   --dry-run    archive and sign, but upload nothing
#   --project    the .xcodeproj or .xcworkspace, when the folder has several
#   --platform   defaults to ios when the app supports it, otherwise macos
#
# Uses automatic signing with the Apple account signed in to Xcode, and lets
# Xcode choose the build number. Never edits the project or commits anything.

set -uo pipefail

fail() { echo "$*" >&2; exit 1; }
usage() { sed -n '2,11s/^# \{0,1\}//p' "$0"; }

dry_run=no; scheme=""; project=""; platform=""
while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run) dry_run=yes ;;
        --scheme|--project|--platform)
            [ $# -ge 2 ] || fail "$1 needs a value"
            case "$1" in --scheme) scheme="$2" ;; --project) project="$2" ;; --platform) platform="$2" ;; esac
            shift ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
    shift
done

# A workspace wins over a project, as it does when you open the folder in Xcode.
if [ -z "$project" ]; then
    shopt -s nullglob
    found=(*.xcworkspace); [ ${#found[@]} -gt 0 ] || found=(*.xcodeproj)
    [ ${#found[@]} -gt 0 ] || fail "No Xcode project in $(pwd)."
    [ ${#found[@]} -eq 1 ] || fail "More than one project here, choose one with --project: ${found[*]}"
    project="${found[0]}"
fi
[ -e "$project" ] || fail "No such project: $project"
case "$project" in
    *.xcworkspace|*.xcworkspace/) source=(-workspace "$project") ;;
    *) source=(-project "$project") ;;
esac

# The only scheme, or the one named after the project.
if [ -z "$scheme" ]; then
    scheme="$(xcodebuild -list -json "${source[@]}" 2>/dev/null | /usr/bin/python3 -c '
import json, os, sys
info = json.load(sys.stdin)
schemes = (info.get("workspace") or info.get("project") or {}).get("schemes") or []
name = os.path.splitext(os.path.basename(sys.argv[1].rstrip("/")))[0]
if name in schemes: print(name)
elif len(schemes) == 1: print(schemes[0])
else: sys.exit("Choose a scheme with --scheme: " + ", ".join(schemes))' "$project")" || exit 1
fi

# Bundle ID, team, version and platforms of the app this scheme builds.
settings="$(xcodebuild -showBuildSettings -json "${source[@]}" -scheme "$scheme" -configuration Release 2>/dev/null | /usr/bin/python3 -c '
import json, sys
apps = [t["buildSettings"] for t in json.load(sys.stdin)
        if t["buildSettings"].get("PRODUCT_TYPE") == "com.apple.product-type.application"]
if not apps: sys.exit("That scheme does not build an app.")
for key in ("PRODUCT_BUNDLE_IDENTIFIER", "DEVELOPMENT_TEAM", "MARKETING_VERSION", "SUPPORTED_PLATFORMS"):
    print(apps[0].get(key, ""))')" || fail "Couldn't read the settings of scheme \"$scheme\"."
{ read -r bundle; read -r team; read -r version; read -r supported; } <<<"$settings"
[ -n "$team" ] || fail "No team is set. Choose one in Xcode: target > Signing & Capabilities."

if [ -z "$platform" ]; then
    case " $supported " in *" iphoneos "*) platform=ios ;; *" macosx "*) platform=macos ;;
        *" appletvos "*) platform=tvos ;; *" xros "*) platform=visionos ;; esac
fi
case "$platform" in
    ios) destination="generic/platform=iOS" ;;
    macos) destination="generic/platform=macOS" ;;
    tvos) destination="generic/platform=tvOS" ;;
    visionos) destination="generic/platform=visionOS" ;;
    *) fail "Unknown platform: ${platform:-none found}" ;;
esac

# Archives go where Xcode's Organizer lists them; nothing is written to the project.
name="$(printf '%s' "$scheme" | tr -c 'A-Za-z0-9._-' '-')-$platform"
stamp="$(date +%Y-%m-%d-%H%M%S)"
logs="$HOME/Library/Logs/testflight"; mkdir -p "$logs"
work="$(mktemp -d "${TMPDIR:-/tmp}/testflight.XXXXXX")"
if [ "$dry_run" = yes ]; then
    archive="$work/$name.xcarchive"; send=export; account=()
else
    archive="$HOME/Library/Developer/Xcode/Archives/$(date +%Y-%m-%d)/$name-$stamp.xcarchive"
    send=upload; account=(-allowProvisioningUpdates)
    mkdir -p "$(dirname "$archive")"
fi

options="$work/ExportOptions.plist"
plutil -create xml1 "$options"
plutil -insert method -string app-store-connect "$options"
plutil -insert destination -string "$send" "$options"
plutil -insert teamID -string "$team" "$options"
plutil -insert signingStyle -string automatic "$options"
plutil -insert uploadSymbols -bool true "$options"
plutil -insert manageAppVersionAndBuildNumber -bool true "$options"

run() {  # run <log> <command...>: quiet unless it fails
    local log="$1"; shift
    if ! "$@" >"$log" 2>&1; then
        grep -E "error:|\*\* .* FAILED" "$log" | sort -u | head -20 >&2
        fail "Failed. Full log: $log"
    fi
}

echo "$scheme $version ($bundle) for $platform"
echo "==> Archiving"
run "$logs/$name-$stamp-archive.log" xcodebuild archive "${source[@]}" -scheme "$scheme" \
    -configuration Release -destination "$destination" -archivePath "$archive" ${account[@]+"${account[@]}"}

if [ "$dry_run" = yes ]; then echo "==> Signing (dry run)"; else echo "==> Uploading"; fi
run "$logs/$name-$stamp-export.log" xcodebuild -exportArchive -archivePath "$archive" \
    -exportOptionsPlist "$options" -exportPath "$work/export" ${account[@]+"${account[@]}"}

if [ "$dry_run" = yes ]; then
    echo "Dry run passed, nothing was uploaded. Signed app: $work/export"
else
    echo "Uploaded. It appears in TestFlight after processing, usually within 30 minutes."
fi
