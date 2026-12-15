import QtQuick

// The shell's service for this plugin, and its only job: say which bar's
// Panel owns the IPC target. The bar builds Panel.qml once per monitor, and
// only one IpcHandler for `io.github.grichard99.omaproton-vpn` may be
// enabled (a second logs "another handler is registered" and is ignored).
// A panel joins when it has this service and leaves when destroyed, so
// `omarchy-shell io.github.grichard99.omaproton-vpn ...` still answers after a monitor's bar
// goes away. (Quickshell also promotes a handler that was refused once the
// registered one goes, so the order of the two `enabled` updates at a
// hand-over doesn't matter.) The VPN state stays in Service.qml, a private
// child of each panel; nothing here touches it.
QtObject {
  property var ipcWidgets: []
  readonly property var ipcOwner: ipcWidgets.filter(function (w) { return !!w })[0] || null
  function joinIpc(widget) {
    if (widget && ipcWidgets.indexOf(widget) < 0) ipcWidgets = ipcWidgets.concat([widget])
  }
  function leaveIpc(widget) {
    // Anything already gone reads null: dropped here too.
    ipcWidgets = ipcWidgets.filter(function (w) { return w && w !== widget })
  }
}
