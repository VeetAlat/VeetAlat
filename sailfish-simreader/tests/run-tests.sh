#!/bin/sh
#
# Builds and runs the SimReader test suite. SimDecode is exercised directly;
# SimReader is run against a C++ fake ofono on a private D-Bus system bus.
#
# Run it from anywhere:
#   tests/run-tests.sh
# With the Sailfish SDK on PATH it builds for the i486 target and runs the
# tests there; without it, it re-runs itself inside the community SDK Docker
# image (no SDK install needed). dbus-daemon must be available in whichever
# environment actually runs the tests (it is, in the SDK image).

set -eu

HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
SDK_VERSION=4.6.0.13
TARGET=SailfishOS-$SDK_VERSION-i486

if ! command -v sb2 > /dev/null 2>&1; then
    echo ">> no Sailfish SDK here; running the tests inside Docker"
    exec docker run --rm -v "$ROOT:/home/mersdk/src" -w /home/mersdk/src \
        "coderus/sailfishos-platform-sdk:$SDK_VERSION" \
        sh tests/run-tests.sh
fi

cd "$HERE"
echo ">> building tst_simreader for $TARGET"
# sb2 drives the target toolchain directly (mb2 insists on an RPM spec).
sb2 -t "$TARGET" qmake tst_simreader.pro
sb2 -t "$TARGET" make

# The bus socket must live somewhere the i486 test binary can see it too.
# Under the Sailfish SDK the tests run through sb2, which hides /tmp but shares
# the source tree, so keep the private bus inside the project directory.
WORK="$HERE/.busrun"
BUS_PID=
# shellcheck disable=SC2317  # called via trap
cleanup() {
    [ -n "$BUS_PID" ] && kill "$BUS_PID" 2> /dev/null
    rm -rf "$WORK"
}
trap cleanup EXIT
rm -rf "$WORK"
mkdir -p "$WORK"

cat > "$WORK/bus.conf" <<EOF
<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN"
 "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig>
  <type>custom</type>
  <listen>unix:path=$WORK/bus</listen>
  <policy context="default">
    <allow user="*"/>
    <allow own="*"/>
    <allow send_destination="*"/>
    <allow receive_sender="*"/>
  </policy>
</busconfig>
EOF

dbus-daemon --config-file="$WORK/bus.conf" --nofork 2> /dev/null &
BUS_PID=$!
ADDR="unix:path=$WORK/bus"

i=0
until [ -S "$WORK/bus" ] || [ "$i" -gt 50 ]; do sleep 0.1; i=$((i + 1)); done

echo ">> running tests against the fake ofono on $ADDR"
export DBUS_SYSTEM_BUS_ADDRESS="$ADDR"
sb2 -t "$TARGET" ./tst_simreader
