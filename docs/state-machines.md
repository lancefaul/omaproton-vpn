# State machines

## IPC owner (`IpcRegistry.qml` `ipcWidgets`, `Panel.qml` `joinIpc`)

The bar builds `Panel.qml` once per monitor; only one `IpcHandler` for
`io.github.grichard99.omaproton-vpn` may be enabled (a second logs "another handler is registered" and
is ignored). `ipcWidgets` lists the panels in join order; `ipcOwner` is the first that isn't gone, and
only its handler is enabled. Each panel remembers the service it joined (`ipcService`).

| State | Event | To |
| --- | --- | --- |
| panel not listed | it gets a service (`onCompleted` / `onServiceChanged`) | listed last; owner if first |
| listed in service S | its `service` changes (to null or another) | left S first, then joins the new one if any |
| listed | destroyed (monitor's bar gone) | left through `ipcService`; the next panel owns the target |

Hand-over order doesn't matter: Quickshell promotes a refused handler once the registered one goes.
Tested by `tests/ipc-owner.sh` (first answers; service drops out and back; owner destroyed; no second
handler registered).
