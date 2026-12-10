#!/bin/sh
# Installs the latest CmdLingo release into /Applications (or the folder given as the first argument).
# A download made with curl is not quarantined, so macOS opens the app without the
# "Apple could not verify" warning that browser downloads get.
set -eu

dir="${1:-/Applications}"
url=$(curl -fsSL https://api.github.com/repos/dvavatsioulas/CmdLingo/releases/latest |
  sed -n 's/.*"browser_download_url": *"\(https:\/\/github\.com\/dvavatsioulas\/CmdLingo\/[^"]*\.zip\)".*/\1/p' | head -n 1)
[ -n "$url" ] || { echo "Could not find the latest CmdLingo release." >&2; exit 1; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl -fsSL "$url" -o "$tmp/CmdLingo.zip"
ditto -x -k "$tmp/CmdLingo.zip" "$tmp"
# Only install a build signed with the CmdLingo developer's certificate.
codesign --verify --strict \
  -R='identifier "app.cmdlingo.CmdLingo" and certificate root = H"c893892259410a05292d219207f40fb5fe8ac668"' \
  "$tmp/CmdLingo.app" || { echo "The download is not a genuine CmdLingo build." >&2; exit 1; }

if [ -d "$dir/CmdLingo.app" ]; then # upgrading: quit the old copy first
  pkill -x CmdLingo 2>/dev/null || true
  rm -rf "$dir/CmdLingo.app"
fi
ditto "$tmp/CmdLingo.app" "$dir/CmdLingo.app"
open "$dir/CmdLingo.app"
echo "CmdLingo is installed in $dir. Allow Input Monitoring when macOS asks."
