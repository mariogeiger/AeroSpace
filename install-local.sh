#!/bin/bash
# Installs the build from build-local.sh in place of Homebrew's aerospace cask, at the same paths: AeroSpace.app in
# /Applications, and the CLI, man pages and shell completions in Homebrew's prefix, which is also where AeroSpace's
# exec-and-forget PATH finds the CLI. Then restarts AeroSpace. A new signing identity needs Accessibility granted again.
set -euo pipefail
cd "$(dirname "$0")"

build=.local-build
test -d "$build/AeroSpace.app" || { echo "No $build/AeroSpace.app: run build-local.sh first" >&2; exit 1; }
prefix="$(brew --prefix)"

if brew list --cask aerospace &> /dev/null; then
    brew uninstall --cask aerospace # It owns the same paths
fi
if pkill -x AeroSpace; then
    while pgrep -qx AeroSpace; do sleep 0.1; done
fi

rm -rf /Applications/AeroSpace.app
cp -R "$build/AeroSpace.app" /Applications/
install -m 755 "$build/aerospace" "$prefix/bin/aerospace"
install -m 644 "$build"/man/*.1 "$prefix/share/man/man1/"
install -m 644 "$build/completion/_aerospace" "$prefix/share/zsh/site-functions/_aerospace"
install -m 644 "$build/completion/aerospace" "$prefix/etc/bash_completion.d/aerospace"
mkdir -p "$prefix/share/fish/vendor_completions.d"
install -m 644 "$build/completion/aerospace.fish" "$prefix/share/fish/vendor_completions.d/aerospace.fish"

open /Applications/AeroSpace.app
echo "Installed AeroSpace $(head -1 "$build/build-info.txt")"
