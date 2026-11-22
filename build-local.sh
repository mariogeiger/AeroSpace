#!/bin/bash
# Builds AeroSpace for this Mac into .local-build/: AeroSpace.app, the aerospace CLI, man pages and shell completions,
# as build-release.sh does, but for the native architecture only and with only Xcode, cargo and the system Ruby
# (no bash 5, swiftly, fish or Ruby 3). Both binaries embed this checkout's version and git hash.
# Install the result with install-local.sh.
#
#   ./build-local.sh [--codesign-identity <identity>]   (see `security find-identity -v -p codesigning`)
set -euo pipefail
cd "$(dirname "$0")"

codesign_identity="aerospace-codesign-certificate"
while test $# -gt 0; do
    case $1 in
        --codesign-identity) codesign_identity="$2"; shift 2 ;;
        *) echo "Unknown option $1" >&2; exit 1 ;;
    esac
done

# As build-release.sh: Package.swift targets this Mac's macOS unless told the project's minimum
source ./versions.sh
export SWIFTPM_MACOS_MIN_DEPLOYMENT_TARGET=$MACOS_MIN_DEPLOYMENT_TARGET

out="$PWD/.local-build"
deps="$PWD/.deps/local-build"
arch="$(uname -m)"
rm -rf "$out" && mkdir -p "$out" "$deps"

# The same build info as build-release.sh: version, git hash, short git hash
version="$(git describe --tags --match 'v*' | sed 's/^v//')"
build_info="$out/build-info.txt"
printf '%s\n%s\n%s\n' "$version" "$(git rev-parse HEAD)" "$(git rev-parse --short HEAD)" > "$build_info"

### CLI
xcrun swift build -c release --arch "$arch" --product aerospace \
    -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __aero_build -Xlinker "$build_info"
cp "$(xcrun swift build -c release --arch "$arch" --product aerospace --show-bin-path)/aerospace" "$out/aerospace"
codesign -s "$codesign_identity" "$out/aerospace"

### App
# TOOLCHAINS: the committed project names upstream's swiftly toolchain; build with Xcode's own instead
(cd xcode && xcrun xcodebuild clean build \
    -scheme AeroSpace \
    -destination "generic/platform=macOS" \
    -configuration Release \
    -derivedDataPath .xcode-build \
    ARCHS="$arch" \
    TOOLCHAINS=com.apple.dt.toolchain.XcodeDefault \
    MARKETING_VERSION="$version" \
    AEROSPACE_CODE_SIGN_IDENTITY="$codesign_identity" \
    AEROSPACE_BUILD_INFO_LDFLAGS="-sectcreate __TEXT __aero_build $build_info")
cp -R xcode/.xcode-build/Build/Products/Release/AeroSpace.app "$out/"
codesign -v "$out/AeroSpace.app"

### Man pages, with the asciidoctor version pinned in Gemfile
asciidoctor_version="$(sed -n "s/^gem 'asciidoctor', '\(.*\)'$/\1/p" Gemfile)"
gems="$deps/gems-asciidoctor-$asciidoctor_version"
test -x "$gems/bin/asciidoctor" ||
    /usr/bin/gem install --install-dir "$gems" --no-document asciidoctor -v "$asciidoctor_version"
GEM_HOME="$gems" GEM_PATH="$gems" /usr/bin/ruby "$gems/bin/asciidoctor" -b manpage -D "$out/man" docs/aerospace*.adoc
# As build-docs.sh: groff's \[ti] keeps gman from rendering .~ and /~ as ligatures
sed -E -i '' 's|\.~|\.\\[ti]|g; s|/~|/\\[ti]|g' "$out/man/aerospace-test.1"

### Shell completions, with the complgen revision pinned in script/install-dep.sh
complgen_rev="$(sed -n 's/^ *complgen_rev=//p' script/install-dep.sh)"
complgen="$deps/complgen-$complgen_rev/bin/complgen"
test -x "$complgen" ||
    cargo install --git https://github.com/adaszko/complgen --rev "$complgen_rev" --root "$deps/complgen-$complgen_rev"
mkdir -p "$out/completion"
"$complgen" aot grammar/commands-bnf-grammar.txt \
    --zsh-script "$out/completion/_aerospace" \
    --fish-script "$out/completion/aerospace.fish" \
    --bash-script "$out/completion/aerospace"
zsh -c "autoload -Uz compinit; compinit; source '$out/completion/_aerospace'"

echo "Built AeroSpace $version into $out"
