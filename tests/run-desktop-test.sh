#!/usr/bin/env bash
set -euo pipefail

project="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
scratch="$(mktemp -d)"
trap 'rm -rf -- "$scratch"' EXIT
theme="$scratch/data/plasma/look-and-feel/org.yorikas.desktoptst"
mkdir -p "$theme/contents/splash" "$scratch/config" "$scratch/cache" "$scratch/runtime"
chmod 700 "$scratch/runtime"
cp "$project"/contents/ui/* "$project"/windows/{DesktopWindow,DesktopSmoke}.qml "$theme/contents/splash/"
cp "$project/tests/DesktopSplash.qml" "$theme/contents/splash/Splash.qml"
printf '%s\n' '{"KPackageStructure":"Plasma/LookAndFeel","KPlugin":{"Id":"org.yorikas.desktoptst","Name":"Desktop test"}}' > "$theme/metadata.json"
status=0
env -u DBUS_SESSION_BUS_ADDRESS -u DISPLAY -u WAYLAND_DISPLAY HOME="$scratch" XDG_RUNTIME_DIR="$scratch/runtime" XDG_CONFIG_HOME="$scratch/config" XDG_DATA_HOME="$scratch/data" XDG_CACHE_HOME="$scratch/cache" TZ=Europe/Athens QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software timeout 6s ksplashqml --test --window --nofork org.yorikas.desktoptst > "$scratch/console.log" 2>&1 || status=$?
cat "$scratch/console.log"
[[ "$status" == 0 || "$status" == 124 ]] && grep -q 'WINDOWS DESKTOP SMOKE TEST PASSED' "$scratch/console.log" && ! grep -Eq 'HARNESS FAILED|SMOKE TEST FAILED|TypeError:|ReferenceError:|Cannot assign|Binding loop|Unable to assign|[Ee]rror loading QML' "$scratch/console.log"
