#!/usr/bin/env bash
# IpcRegistry.qml's one-IPC-handler rule, off-screen: two bars' panels join, only
# the first answers `quickshell ipc call io.github.grichard99.omaproton-vpn`, the second takes over when the
# first is destroyed, and Quickshell never logs "another handler is
# registered" (it did once per bar, 2026-12-14).
#
#   tests/ipc-owner.sh        exit 0 when every check passes
#
# Timer gaps (4 s) are wider than an ipc client call (3 s timeout).
# A scratch HOME and runtime dir; no D-Bus, no Hyprland. The widgets are
# stand-ins carrying Panel.qml's own `enabled` binding and its join/leave
# lines (between `ipc-join:begin` and `:end`, hooks included), since Panel can't
# load without a bar. Never touches the VPN, the login or the keyring.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
cfg="$scratch/config"
mkdir -p "$cfg" "$scratch/home/run"
chmod 700 "$scratch/home/run"
cp "$here/IpcRegistry.qml" "$cfg/"
binding=$(grep -o 'enabled: root.service .*' "$here/Panel.qml")
[ -n "$binding" ] || { echo "FAIL Panel.qml's IpcHandler binding changed: update this test"; exit 1; }
join=$(sed -n '/ipc-join:begin/,/ipc-join:end/p' "$here/Panel.qml")
[ -n "$join" ] || { echo "FAIL Panel.qml's ipc-join block is gone: update this test"; exit 1; }
cat > "$cfg/Bar.qml" <<QML
import QtQuick
import Quickshell
import Quickshell.Io
Scope {
  id: root
  property string name
  property var service: null
  IpcHandler {
    target: "io.github.grichard99.omaproton-vpn"
    $binding
    function who(): string { return root.name }
  }
$join
}
QML
cat > "$cfg/shell.qml" <<'QML'
import QtQuick
import Quickshell
ShellRoot {
  id: shell
  property var service: IpcRegistry {}
  property var bars: []
  Component.onCompleted: {
    var c = Qt.createComponent("Bar.qml")
    bars = [c.createObject(shell, { name: "DP-1", service: service }),
            c.createObject(shell, { name: "DP-3", service: service })]
    console.log("READY")
  }
  // DP-1's service drops out and comes back: it must not keep the target
  // with its handler off. Then the owner's (DP-3's) bar goes.
  property Timer blip: Timer { interval: 4000; running: true; onTriggered: { shell.bars[0].service = null; console.log("BLIPPED") } }
  property Timer back: Timer { interval: 8000; running: true; onTriggered: { shell.bars[0].service = shell.service; console.log("BACK") } }
  property Timer drop: Timer { interval: 12000; running: true; onTriggered: { shell.bars[1].destroy(); console.log("DROPPED") } }
  property Timer quit: Timer { interval: 16000; running: true; onTriggered: Qt.exit(0) }
}
QML
env -u QT_QPA_PLATFORMTHEME -u WAYLAND_DISPLAY -u DBUS_SESSION_BUS_ADDRESS -u HYPRLAND_INSTANCE_SIGNATURE \
  QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 HOME="$scratch/home" XDG_RUNTIME_DIR="$scratch/home/run" \
  timeout 30 /usr/bin/quickshell -p "$cfg/shell.qml" >"$scratch/out.log" 2>&1 &
call() {
  HOME="$scratch/home" XDG_RUNTIME_DIR="$scratch/home/run" \
    timeout 3 /usr/bin/quickshell ipc --any-display -p "$cfg/shell.qml" call io.github.grichard99.omaproton-vpn who 2>&1
}
failed=0
check() { if [ "$2" = "$3" ]; then echo "PASS $1"; else echo "FAIL $1: got '$2'"; failed=$((failed + 1)); fi; }
until_log() {
  for _ in $(seq 50); do grep -q "$1" "$scratch/out.log" 2>/dev/null && { sleep 0.5; return 0; }; sleep 0.2; done
  echo "FAIL quickshell never logged $1"; failed=$((failed + 1)); return 1
}
until_log READY && check "the first bar answers" "$(call)" "DP-1"
until_log BLIPPED && check "its service gone, the next answers" "$(call)" "DP-3"
until_log BACK && check "back, it joins behind the next" "$(call)" "DP-3"
until_log DROPPED && check "the owner's bar gone, the other answers" "$(call)" "DP-1"
wait || { echo "FAIL quickshell exited $?"; failed=$((failed + 1)); }
if grep -q "another handler is registered" "$scratch/out.log"; then
  echo "FAIL a second handler was registered"; failed=$((failed + 1))
else
  echo "PASS no second handler registered"
fi
grep -E "ERROR|WARN.*(qml|scene)" "$scratch/out.log" | sed 's/\x1b\[[0-9;]*m//g' || true
[ "$failed" = 0 ] && echo "ALL PASSED" || { echo "$failed FAILED"; exit 1; }
