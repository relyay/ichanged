#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p Vendor .build
for item in Game.ini Game.rgss2a Audio Fonts; do
    [[ -e "GameData/Changed/$item" ]] || { echo "Missing GameData/Changed/$item" >&2; exit 1; }
done
swiftc Sources/Changed/{Input,Language,Storage}.swift Tests/main.swift -o .build/tests
.build/tests
fetch() {
    local file=".build/$1.tgz"
    if [[ ! -e "$file" ]]; then
        curl --retry 3 -fL "$2" -o "$file.part"
        mv "$file.part" "$file"
    fi
    echo "$3  $file" | sha256sum -c -
    mkdir -p "$4"
    tar -xzf "$file" -C "$4" "${@:5}"
}
fetch mkxp https://github.com/mateo-m/mkxp-z-apple-mobile/releases/download/v42/mkxp-z-ios.tar.gz \
    d00ba27bf0500402dc557676a6c203923b7bb138b76ff4555e2b305dfe7b17a8 Vendor iphoneos include assets licenses.json MANIFEST LINK
fetch angle https://github.com/mateo-m/empo-deps/releases/download/angle-2026-11-19/angle-apple-prebuilt.tar.gz \
    89077b8af161d026da2400f91459d16aac4789db5b69bf5b515104dc4c765460 Vendor/ANGLE iphoneos
tool=$(command -v xtool)
if ! "$tool" --version >/dev/null 2>&1; then
    (cd .build && "$tool" --appimage-extract >/dev/null)
    tool="$PWD/.build/squashfs-root/AppRun"
fi
"$tool" dev build -c release
python3 package.py
