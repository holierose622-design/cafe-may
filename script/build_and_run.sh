#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"
MODE="${1:-run}"
BUILD="$ROOT/.build"
APP="$ROOT/dist/CafeMay.app"
mkdir -p "$BUILD/modules" "$APP/Contents/MacOS" "$APP/Contents/Resources"
if command -v rustc >/dev/null; then
    RUSTC="$(command -v rustc)"
elif [[ -x "$BUILD/rust/bin/rustc" ]]; then
    RUSTC="$BUILD/rust/bin/rustc"
else
    echo "Install the Rust compiler (rustc) or set up .build/rust first." >&2
    exit 1
fi
export MACOSX_DEPLOYMENT_TARGET=13.0
"$RUSTC" --edition 2021 -C opt-level=s -C panic=abort --crate-type staticlib --crate-name cafe_clock Clock/session.rs -o "$BUILD/libcafe_clock.a"
if [[ "$MODE" == "--test" ]]; then
    "$RUSTC" --edition 2021 --test Clock/session.rs -o "$BUILD/clock-tests"
    "$BUILD/clock-tests"
    swiftc -target "$(uname -m)-apple-macosx13.0" -O -module-cache-path "$BUILD/modules" -import-objc-header Clock/bridge.h Sources/Cafe/Preferences.swift Sources/Cafe/Notebook.swift Sources/Cafe/Session.swift Tests/SessionHost.swift -L "$BUILD" -lcafe_clock -o "$BUILD/session-tests"
    settings_test_dir="$(mktemp -d)"
    "$BUILD/session-tests" "$settings_test_dir" write
    "$BUILD/session-tests" "$settings_test_dir" read
    "$BUILD/session-tests" "$settings_test_dir" check-change
    "$BUILD/session-tests" "$settings_test_dir" session
    exit
fi
swiftc -target "$(uname -m)-apple-macosx13.0" -parse-as-library -O -module-cache-path "$BUILD/modules" -import-objc-header Clock/bridge.h Sources/Cafe/*.swift -L "$BUILD" -lcafe_clock -Xlinker -dead_strip -o "$BUILD/CafeMay"
install -m 755 "$BUILD/CafeMay" "$APP/Contents/MacOS/CafeMay"
if [[ -d Assets/Fonts ]]; then cp -R Assets/Fonts "$APP/Contents/Resources/"; fi
cp -R Assets/Rig "$APP/Contents/Resources/"
cp Assets/*.wav Assets/AppIcon.icns "$APP/Contents/Resources/"
cp AppInfo.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP" >/dev/null
case "$MODE" in
    --build) ;;
    run|--verify)
        /usr/bin/open "$APP"
        if [[ "$MODE" == "--verify" ]]; then sleep 1; pgrep -x CafeMay >/dev/null; fi ;;
    *) echo "usage: $0 [--build|--test|--verify]" >&2; exit 2 ;;
esac
