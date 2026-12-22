#!/bin/sh
#
# Checks the patch the way Patchmanager uses it, on copies of the home
# screen's files from Sailfish OS 4.6 and from the phone (5.2): AppLayer.qml
# (VeetPatched's fixtures) and HomeLayer.qml (Jolla's own, when
# ../sailfish-veetpatched/tests/get-jolla-files.sh has fetched them; else
# VeetPatched's stand-in). "Already applied?" (a reverse dry run must fail),
# a dry run, applying, and taking it off again. Exact matches only (no
# fuzz). Also checks the bar's files and the diff's Loaders are the same as
# VeetPatched's, where they're tested, and that the package installs them
# all. Run: sh tests/test_patch.sh

HERE=$(cd "$(dirname "$0")/.." && pwd)
VP="$HERE/../sailfish-veetpatched"
FIX="$VP/tests/fixtures"
PATCH="$HERE/patch/unified_diff.patch"
LAYERS=usr/share/lipstick-jolla-home-qt5/layers
W=$(mktemp -d)
trap 'rm -rf "$W"' EXIT
PASS=0; FAIL=0
check() {
    if [ "$2" = 0 ]; then echo "ok   - $1"; PASS=$((PASS + 1)); else echo "FAIL - $1"; FAIL=$((FAIL + 1)); fi
}
pm() { patch -p1 --fuzz=0 -d "$W/root" "$@" < "$PATCH" > "$W/patch.out" 2>&1; }

for v in 4.6 5.2; do
    rm -rf "$W/root"; mkdir -p "$W/root/$LAYERS"
    cp "$FIX/AppLayer-$v.qml" "$W/orig-AppLayer.qml"
    real=$(ls -d "$VP/tests/.jolla/$v".*/ 2> /dev/null | head -n 1)
    if [ -n "$real" ] && [ -f "$real/HomeLayer.qml" ]; then
        cp "$real/HomeLayer.qml" "$W/orig-HomeLayer.qml"; home="Jolla's HomeLayer.qml"
    else
        echo "skip - Jolla's own HomeLayer.qml for $v isn't here ($VP/tests/get-jolla-files.sh fetches it); using the stand-in"
        cp "$FIX/HomeLayer-standin.qml" "$W/orig-HomeLayer.qml"; home="the stand-in HomeLayer.qml"
    fi
    cp "$W/orig-AppLayer.qml" "$W/root/$LAYERS/AppLayer.qml"
    cp "$W/orig-HomeLayer.qml" "$W/root/$LAYERS/HomeLayer.qml"
    ! pm -R --dry-run; check "$v: not taken as already applied" $?
    pm --dry-run; check "$v: the dry run passes" $?
    pm; check "$v: it applies" $?
    ! ls "$W/root/$LAYERS" | grep -q -E '\.rej$'; check "$v: nothing rejected" $?

    A="$W/root/$LAYERS/AppLayer.qml"
    [ "$(grep -c 'source: "file:///usr/share/sailfishos-patch-statusbar/NotchStatusBar.qml"' "$A")" = 1 ] &&
        ! grep -q 'homeStatusBar' "$A"
    check "$v: AppLayer.qml gets the app layer's Loader, once" $?
    [ "$(tail -n 1 "$A")" = "}" ] && grep -B1 -A11 '^    // StatusBar patch' "$A" | head -n 1 | grep -qx ""
    check "$v: inside the app layer, at its end" $?

    H="$W/root/$LAYERS/HomeLayer.qml"
    [ "$(grep -c 'source: "file:///usr/share/sailfishos-patch-statusbar/NotchStatusBar.qml"' "$H")" = 1 ] &&
        grep -q '^        property Item homeStatusBar: statusBar$' "$H"
    check "$v: $home gets the home screen's Loader, once" $?
    [ "$(tail -n 1 "$H")" = "}" ] && [ "$(tail -n 2 "$H" | head -n 1)" = "    }" ] &&
        [ "$(grep -A15 '^    // StatusBar patch' "$H" | tail -n 1)" = "}" ]
    check "$v: inside the home screen's root, at its end" $?

    if [ "$v" = 5.2 ]; then
        # The phone's files: exactly where the diff says (4.6's are shorter,
        # so there they go in a few lines earlier, which is fine).
        ! grep -q -i -E "offset|fuzz" "$W/patch.out" || [ "$home" != "Jolla's HomeLayer.qml" ]
        check "$v: right where the diff says, no offset" $?
    fi
    pm -R --dry-run; check "$v: Patchmanager sees it as applied" $?
    pm -R; cmp -s "$W/orig-AppLayer.qml" "$A" && cmp -s "$W/orig-HomeLayer.qml" "$H"
    check "$v: taking it off gives both originals, byte for byte" $?
done

# The diff's Loaders are VeetPatched's blocks (tested there, in the SDK),
# loading the bar from this package's folder.
loader_in_diff() {   # the Loader the diff adds to file $1
    awk -v f="$1" '
        /^\+\+\+ / { on = index($0, f) > 0; next }
        on && /^\+    Loader \{$/ { take = 1 }
        on && take { print substr($0, 2) }
        on && take && /^\+    \}$/ { take = 0 }' "$PATCH"
}
loader_in_block() {   # VeetPatched's, with our folder
    sed -n '/^    Loader {$/,/^    }$/p' "$VP/patches/$1/block.qml" |
        sed 's|/usr/share/veetpatched/patches/statusbar/|/usr/share/sailfishos-patch-statusbar/|'
}
loader_in_diff AppLayer.qml > "$W/a"; loader_in_block statusbar > "$W/b"
[ -s "$W/a" ] && cmp -s "$W/a" "$W/b"; check "the app layer's Loader is VeetPatched's StatusBar block" $?
loader_in_diff HomeLayer.qml > "$W/a"; loader_in_block statusbar-home > "$W/b"
[ -s "$W/a" ] && cmp -s "$W/a" "$W/b"; check "the home screen's Loader is VeetPatched's StatusBar-on-the-home-screen block" $?

for f in NotchStatusBar CompactBattery BatteryFromMce BatteryFromIndicator BatteryFromSettings; do
    cmp -s "$HERE/qml/$f.qml" "$VP/patches/statusbar/$f.qml"
    check "$f.qml is VeetPatched's, as tested there" $?
    grep -q "qml/$f.qml\|qml/\*.qml" "$HERE/rpm/sailfishos-patch-statusbar.spec"; check "$f.qml is installed" $?
done
python3 -c 'import json, sys; d = json.load(open(sys.argv[1])); sys.exit(0 if all(k in d for k in ("display_name", "description", "category", "infos")) and d["infos"].get("version") else 1)' \
    "$HERE/patch/patch.json"
check "patch.json is valid, with what Patchmanager shows" $?
v_json=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["infos"]["version"])' "$HERE/patch/patch.json")
v_spec=$(sed -n 's/^Version: *//p' "$HERE/rpm/sailfishos-patch-statusbar.spec")
[ "$v_json" = "$v_spec" ]; check "patch.json and the package have the same version ($v_spec)" $?

echo; echo "$PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
