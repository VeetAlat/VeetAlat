#!/bin/sh
#
# Builds the RPM with the community Sailfish SDK Docker image, no SDK
# install needed. Usage: ./build-rpm.sh [aarch64|armv7hl|i486]
# The package lands in RPMS/.

set -eu

SDK_VERSION=4.6.0.13
ARCH=${1:-aarch64}
HERE=$(cd "$(dirname "$0")" && pwd)

# This is an in-source build, so left-over objects from a different target
# (e.g. an i486 test build) would be silently repackaged for the wrong
# architecture. Start every build from a clean tree.
rm -f "$HERE"/*.o "$HERE"/moc_*.cpp "$HERE"/moc_*.h "$HERE"/Makefile \
      "$HERE"/.qmake.stash "$HERE"/simreader 2> /dev/null || true

docker run --rm -v "$HERE:/home/mersdk/src" -w /home/mersdk/src \
    "coderus/sailfishos-platform-sdk:$SDK_VERSION" \
    sh -c "rm -rf installroot *.o moc_* Makefile .qmake.stash simreader;
           mb2 -t 'SailfishOS-$SDK_VERSION-$ARCH' build"
