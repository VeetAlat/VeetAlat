#!/bin/sh
#
# Fetches the home screen's own AppLayer.qml and HomeLayer.qml for Sailfish
# OS 4.6 and 5.2 (the phone's version) from Jolla's public package
# repository, so the tests can check the patches against the real files.
# They're Jolla's (HomeLayer.qml says "License: Proprietary"), so they're
# not kept in git: they go in tests/.jolla/, which git ignores, and the
# tests use them when they're there. Needs curl, gunzip and python3 (with
# the zstandard module: pip install zstandard). Run: sh tests/get-jolla-files.sh

set -eu

HERE=$(cd "$(dirname "$0")" && pwd)
LAYERS=usr/share/lipstick-jolla-home-qt5/layers

for v in 4.6.0.13 5.2.0.15; do
    d="$HERE/.jolla/$v"
    if [ -f "$d/HomeLayer.qml" ] && [ -f "$d/AppLayer.qml" ]; then
        echo "$v: already here ($(cat "$d/source" 2> /dev/null))"
        continue
    fi
    mkdir -p "$d"
    base="https://releases.jolla.com/releases/$v/jolla/aarch64"
    primary=$(curl -fsS "$base/repodata/repomd.xml" | grep -o 'repodata/[^"]*primary\.xml\.gz' | head -n 1)
    rpm=$(curl -fsS "$base/$primary" | gunzip | grep -o 'href="[^"]*/lipstick-jolla-home-qt5-[0-9][^"]*\.rpm"' |
        head -n 1 | sed 's/^href="//; s/"$//')
    [ -n "$rpm" ] || { echo "$v: no lipstick-jolla-home-qt5 in the repository" >&2; exit 1; }
    curl -fsS -o "$d/package.rpm" "$base/$rpm"
    python3 -I "$HERE/rpm-files.py" "$d/package.rpm" "$d" "$LAYERS/HomeLayer.qml" "$LAYERS/AppLayer.qml"
    rm -f "$d/package.rpm"
    basename "$rpm" > "$d/source"
    echo "$v: $(cat "$d/source")"
done
