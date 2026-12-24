#!/bin/sh
#
# End-to-end test in the Sailfish SDK (Docker), with Sailfish's own Qt 5.6
# and Silica. Builds a copy of the app with tests/SmokeTest.qml injected,
# runs it twice without a window (the SDK has no GPU) against
# tests/fake-forum.py, and fails on any failed check or QML warning.
#
# Each run ends with "Exit reason and status: signal 11": Silica's cover
# machinery without the phone's home screen (the smallest Silica app with a
# CoverAction does the same). Runs are counted by their "SMOKE DONE" line.

set -eu

SDK_VERSION=4.6.0.13
TARGET=SailfishOS-$SDK_VERSION-i486
PORT=${PORT:-8791}
HERE=$(cd "$(dirname "$0")/.." && pwd)
WORK=$(mktemp -d)

python3 "$HERE/tests/fake-forum.py" "$PORT" > "$WORK/requests.log" 2>&1 &
SERVER=$!
trap 'kill $SERVER 2> /dev/null; rm -rf "$WORK"' EXIT

cp -r "$HERE" "$WORK/app"
rm -rf "$WORK/app/RPMS" "$WORK/app/Makefile" "$WORK/app"/*.o "$WORK/app"/moc_* "$WORK/app/ainews"
python3 "$HERE/tests/inject.py" "$WORK/app" "$HERE/tests/SmokeTest.qml"
chmod -R a+rwX "$WORK"

docker run --rm --network host -v "$WORK/app:/home/mersdk/src" -w /home/mersdk/src \
    "coderus/sailfishos-platform-sdk:$SDK_VERSION" bash -c "
        mb2 -t $TARGET build > build.log 2>&1 || { tail -30 build.log; exit 1; }
        grep -E 'warning:' build.log | grep -v repo || true
        sb2 -t $TARGET -m sdk-install -R rpm -i --nodeps --force RPMS/*.i486.rpm > /dev/null 2>&1
        for run in 1 2; do
            AINEWS_NO_WINDOW=1 AINEWS_SERVER=http://127.0.0.1:$PORT \
            QT_LOGGING_TO_CONSOLE=1 QT_QPA_PLATFORM=minimal:enable_fonts timeout 60 \
                sb2 -t $TARGET /usr/bin/ainews 2>&1 |
                grep -v -E 'dconf|pixel ratio|DPI|^\$' || true
        done" > "$WORK/out.log" 2>&1 || true

cat "$WORK/out.log"
echo
passes=$(grep -c "SMOKE PASS" "$WORK/out.log" || true)
fails=$(grep -c "SMOKE FAIL" "$WORK/out.log" || true)
runs=$(grep -c "SMOKE DONE" "$WORK/out.log" || true)
# CoverWindow.qml is Sailfish's own and misses the phone's home screen here.
# The one picture that isn't there is meant to be missing.
warnings=$(grep -v "SMOKE" "$WORK/out.log" | grep -v "Sailfish/Silica/private/CoverWindow.qml" |
    grep -v -E "missing.png|pictures.invalid" |
    grep -c -E "qml|Error|Warning|warning|unavailable|Binding loop" || true)
anonymous=$(grep -E "^(GET|POST) " "$WORK/requests.log" | grep -c -v "agent=AINews" || true)
pictures=$(grep -c "GET /pictures/one.png" "$WORK/requests.log" || true)

echo "passed: $passes, failed: $fails, runs completed: $runs/2, QML warnings: $warnings," \
     "requests: $(grep -c -E "^(GET|POST) " "$WORK/requests.log"), without the app's name: $anonymous," \
     "times the same picture was downloaded: $pictures"
[ "$fails" -eq 0 ] && [ "$runs" -eq 2 ] && [ "$warnings" -eq 0 ] && [ "$passes" -gt 0 ] \
    && [ "$anonymous" -eq 0 ] && [ "$pictures" -eq 1 ]
