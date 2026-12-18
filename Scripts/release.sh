#!/bin/zsh
# Publishes CmdLingo <version> as the latest GitHub release: sets the version, builds and signs,
# commits, tags, pushes and uploads the zip. Installed copies find it within a day.
# Usage: Scripts/release.sh <version> [notes.md]    (without notes, GitHub lists the commits)
set -euo pipefail
cd "${0:A:h}/.."
die() { echo "release: $*" >&2; exit 1; }

VERSION=${1:-}
NOTES=${2:-}
[[ $VERSION =~ '^[0-9]+(\.[0-9]+){1,2}$' ]] || die "usage: Scripts/release.sh <version like 1.2> [notes.md]"
[[ -z $NOTES || -f $NOTES ]] || die "no notes file $NOTES"
[[ $(git branch --show-current) == main ]] || die "switch to main first"
[[ -z $(git status --porcelain) ]] || die "commit or stash your changes first"
git fetch -q origin --tags
[[ $(git rev-parse HEAD) == $(git rev-parse origin/main) ]] || die "main and origin/main differ"
git rev-parse -q --verify "refs/tags/v$VERSION" >/dev/null && die "v$VERSION already exists"
CURRENT=$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)
[[ $(printf '%s\n' $CURRENT $VERSION | sort -V | tail -n 1) == $VERSION ]] || die "$VERSION is older than $CURRENT"
[[ -f ~/.cmdlingo-signing/signing.keychain-db ]] ||
  die "no signing key in ~/.cmdlingo-signing: restore your backup (a new key would break updates)"

BUILD=$(( $(plutil -extract CFBundleVersion raw Resources/Info.plist) + 1 ))
sed -i '' -e "s|<key>CFBundleShortVersionString</key><string>[^<]*</string>|<key>CFBundleShortVersionString</key><string>$VERSION</string>|" \
  -e "s|<key>CFBundleVersion</key><string>[^<]*</string>|<key>CFBundleVersion</key><string>$BUILD</string>|" Resources/Info.plist
trap '[[ -n $(git status --porcelain Resources/Info.plist) ]] && git checkout -q Resources/Info.plist' EXIT

Scripts/build.sh
SIGNATURE=$(codesign -dvv build/CmdLingo.app 2>&1)
[[ $SIGNATURE == *$'\nAuthority=CmdLingo Code Signing\n'* ]] || die "build is not signed with the CmdLingo key"
ZIP=build/CmdLingo-$VERSION.zip
[[ -f $ZIP ]] || die "missing $ZIP"

git commit -q -m "CmdLingo $VERSION" Resources/Info.plist
git tag -a "v$VERSION" -m "CmdLingo $VERSION"
git push -q origin main "v$VERSION"
if [[ -n $NOTES ]]; then
  gh release create "v$VERSION" $ZIP --title "CmdLingo $VERSION" --notes-file $NOTES
else
  gh release create "v$VERSION" $ZIP --title "CmdLingo $VERSION" --generate-notes
fi
