#!/bin/bash
#
# Builds Kalends.app from the current commit, has Apple notarise it, staples
# the ticket and writes the distributable zip to dist/.
#
#   Scripts/notarize.sh --profile <notarytool keychain profile> --sign <identity>
#
# The profile is created once, by the person who owns the Apple ID, with
# `xcrun notarytool store-credentials`; it lives in their keychain and this
# script only ever sees its name. The identity must be a Developer ID
# Application certificate.
#
# Every check below runs against the file that ships — the zip, unpacked
# again — not against the copy it was made from: a release is only as good as
# what people actually download.

set -euo pipefail

PROFILE=""
IDENTITY=""

while [ $# -gt 0 ]; do
	case "$1" in
		--profile) PROFILE="$2"; shift 2 ;;
		--sign) IDENTITY="$2"; shift 2 ;;
		*) echo "unknown option: $1" >&2; exit 2 ;;
	esac
done

if [ -z "$PROFILE" ] || [ -z "$IDENTITY" ]; then
	echo "usage: Scripts/notarize.sh --profile <keychain profile> --sign <identity>" >&2
	exit 2
fi

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

# A notarised zip has to be traceable to one commit. Untracked files count:
# SwiftPM compiles whatever sits in Sources/, committed or not.
if [ -n "$(git -C "$ROOT" status --porcelain)" ]; then
	echo "the working tree has uncommitted changes; commit or stash them first" >&2
	git -C "$ROOT" status --short >&2
	exit 1
fi
COMMIT="$(git -C "$ROOT" rev-parse --short HEAD)"

WORK="$(mktemp -d /tmp/kalends-notarize.XXXXXX)"
trap 'rm -rf "$WORK"' EXIT

echo "==> building $COMMIT"
"$ROOT/Scripts/build-app.sh" --release --sign "$IDENTITY" --install "$WORK/stage"
APP="$WORK/stage/Kalends.app"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist")"
OUT_DIR="$ROOT/dist"
OUT="$OUT_DIR/Kalends-$VERSION.zip"

# A published artefact is never silently replaced: a second build of the same
# version would have a different checksum from the one already handed out.
if [ -e "$OUT" ]; then
	echo "$OUT already exists; move it away or raise the version" >&2
	exit 1
fi

# Apple rejects anything not signed with Developer ID. Find out here, not after
# the upload.
SIGNATURE="$(codesign -dvv "$APP" 2>&1)"
if ! grep -q "^Authority=Developer ID Application:" <<<"$SIGNATURE"; then
	echo "Kalends.app is not signed with a Developer ID Application certificate" >&2
	exit 1
fi

echo "==> submitting to the notary service (this usually takes a few minutes)"
SUBMISSION="$WORK/submission.zip"
ditto -c -k --keepParent "$APP" "$SUBMISSION"
# notarytool's exit status does not say whether the submission was accepted,
# and a rejected one may still exit non-zero: read the outcome from its JSON,
# so that the notary log is fetched whenever there is a submission to ask about.
RESULT="$(xcrun notarytool submit "$SUBMISSION" --keychain-profile "$PROFILE" \
	--wait --timeout 30m --output-format json)" || true
OUTCOME="$(/usr/bin/python3 -I -c '
import json, sys
try:
    result = json.loads(sys.stdin.read())
except ValueError:
    sys.exit(0)
print(result.get("id", ""), result.get("status", ""))
' <<<"$RESULT")"
read -r ID STATUS <<<"$OUTCOME" || true
if [ -z "${ID:-}" ]; then
	echo "notarytool did not report a submission:" >&2
	echo "$RESULT" >&2
	exit 1
fi
echo "submission $ID: ${STATUS:-unknown}"
if [ "$STATUS" != "Accepted" ]; then
	echo "the notary service did not accept Kalends.app; its log:" >&2
	xcrun notarytool log "$ID" --keychain-profile "$PROFILE" >&2 || true
	exit 1
fi

echo "==> stapling"
# A zip cannot carry a ticket, so it goes on the app, and the zip is made again.
xcrun stapler staple "$APP"
mkdir -p "$OUT_DIR"
ditto -c -k --keepParent "$APP" "$WORK/Kalends-$VERSION.zip"

echo "==> checking the zip that will ship"
ditto -x -k "$WORK/Kalends-$VERSION.zip" "$WORK/shipped"
SHIPPED="$WORK/shipped/Kalends.app"

SHIPPED_VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$SHIPPED/Contents/Info.plist")"
if [ "$SHIPPED_VERSION" != "$VERSION" ]; then
	echo "version drift: built $VERSION, the zip holds $SHIPPED_VERSION" >&2
	exit 1
fi

codesign --verify --strict --deep "$SHIPPED"
SHIPPED_SIGNATURE="$(codesign -dvv "$SHIPPED" 2>&1)"
if ! grep -q "^Authority=Developer ID Application:" <<<"$SHIPPED_SIGNATURE"; then
	echo "the shipped app is not signed with Developer ID" >&2
	exit 1
fi

xcrun stapler validate "$SHIPPED"

# Gatekeeper's own verdict, which is what a person downloading the zip gets.
ASSESSMENT="$(spctl -a -vvv -t exec "$SHIPPED" 2>&1)" || {
	echo "Gatekeeper rejects the shipped app:" >&2
	echo "$ASSESSMENT" >&2
	exit 1
}
if ! grep -q "^source=Notarized Developer ID$" <<<"$ASSESSMENT"; then
	echo "Gatekeeper accepts the app, but not as notarised:" >&2
	echo "$ASSESSMENT" >&2
	exit 1
fi

mv "$WORK/Kalends-$VERSION.zip" "$OUT"

echo
echo "notarised  $OUT"
echo "version    $VERSION"
echo "commit     $COMMIT"
echo "submission $ID"
echo "sha256     $(shasum -a 256 "$OUT" | cut -d' ' -f1)"
