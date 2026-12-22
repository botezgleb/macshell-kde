// MacShell KDE port: a stand-in for Quickshell's ToplevelManager on KWin.
//
// KWin does not offer the wlr foreign-toplevel protocol ToplevelManager needs, so the window list comes from
// kde/bin/macshell-kwin-bridge (a KWin script + a small D-Bus service) instead. The shape is the same as
// ToplevelManager: `toplevels.values` (with valuesChanged) and `activeToplevel`; every window object has
// appId, title, activated, minimized, maximized, fullscreen, activate(), close(), setMinimized(),
// setMaximized(), setFullscreen(). Objects are stable per window, so `indexOf` / `===` keep working.
//
// It also publishes the raw Hyprland-shaped `clients` / `monitors` for the glass, smart-hide and cover checks.

import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: kw

    property bool enabled: true
    readonly property string bridgePath: decodeURIComponent(String(Qt.resolvedUrl("kde/bin/macshell-kwin-bridge")).replace(/^file:\/\//, ""))
    Component.onCompleted: console.log("[kwin] window bridge:", enabled ? bridgePath : "off (Hyprland)")

    // ToplevelManager look-alike
    property QtObject toplevels: QtObject { property var values: [] }
    property var activeToplevel: null

    // raw state (hyprctl-shaped)
    property var clients: []
    property var monitors: []
    property var workspaces: []
    property string activeAddr: ""
    property int desktop: 1
    property int generation: 0          // bumps on every update: something to bind / connect to
    // things KDE asked for (Meta key, Alt+Space, brightness OSD ...), see install_standins() in the bridge
    signal kdeEvent(string name, var value)

    property var _objs: ({})            // address -> window object
    property var _order: []
    property string _fp: ""             // addresses, first seen first (the Dock keeps its order)

    function dispatch(verb, addr, arg) {
        Quickshell.execDetached(["busctl", "--user", "call", "org.macshell.KWinBridge", "/", "org.macshell.KWinBridge",
                                 "Dispatch", "s", "macshell:" + verb + " " + addr + (arg !== undefined ? " " + arg : "")]);
    }

    function _make(addr) {
        var o = { address: addr, appId: "", title: "", activated: false, minimized: false, maximized: false, fullscreen: false,
                  wayland: null, screens: [] };
        o.activate = function () { kw.dispatch("activate", addr); };
        o.close = function () { kw.dispatch("close", addr); };
        o.setMinimized = function (b) { kw.dispatch("setminimized", addr, b ? 1 : 0); };
        o.setMaximized = function (b) { if (!!b !== o.maximized) kw.dispatch("maximize", addr); };
        o.setFullscreen = function (b) { if (!!b !== o.fullscreen) kw.dispatch("fullscreen", addr); };
        // no wayland handle: nothing can be captured on KWin (a non-QObject here made ScreencopyView complain)
        return o;
    }

    function apply(line) {
        var st;
        try { st = JSON.parse(line); } catch (e) { return; }
        if (st.event !== undefined) { kdeEvent(st.event, st.value); return; }
        var cl = st.clients || [], objs = _objs, seen = {}, i, c, o, active = null;
        for (i = 0; i < cl.length; i++) {
            c = cl[i];
            o = objs[c.address];
            if (!o) { o = _make(c.address); objs[c.address] = o; _order.push(c.address); }
            o.appId = c["class"] || "";
            o.title = c.title || "";
            o.minimized = !!c.minimized;
            o.maximized = c.fullscreen === 1;
            o.fullscreen = c.fullscreen === 2;
            o.activated = c.address === st.active;
            if (o.activated) active = o;
            seen[c.address] = true;
        }
        var order = [], vals = [], fp = "";
        for (i = 0; i < _order.length; i++) {
            if (seen[_order[i]]) {
                order.push(_order[i]); vals.push(objs[_order[i]]);
                o = objs[_order[i]];
                fp += o.address + o.appId + "\u0001" + o.title + (o.activated ? 1 : 0) + (o.minimized ? 1 : 0) + (o.maximized ? 1 : 0) + (o.fullscreen ? 1 : 0) + ";";
            }
            else delete objs[_order[i]];
        }
        _order = order;
        clients = cl;
        monitors = st.monitors || [];
        workspaces = st.workspaces || [];
        desktop = st.desktop || 1;
        activeAddr = st.active || "";
        // only when the list or a window's state changed, not on every move / resize (the Dock rebuilds on this)
        if (fp !== _fp) { _fp = fp; toplevels.values = vals; }
        if (activeToplevel !== active) activeToplevel = active;
        generation++;
    }

    Process {
        id: bridge
        running: kw.enabled
        command: ["python3", "-I", kw.bridgePath]
        stdout: SplitParser { onRead: data => kw.apply(data) }
        stderr: SplitParser { onRead: data => console.log(data) }
        onExited: (code, status) => { if (kw.enabled) respawn.restart(); }
    }
    Timer { id: respawn; interval: 2000; onTriggered: bridge.running = true }
}
