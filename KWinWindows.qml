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

    // Quit / Close Window: ask politely; if after 5 s the same windows are all still there and the app has opened no new
    // one (a "Save changes?" dialog), it is probably hung: offer Force Quit, as macOS does. Never kills without a click.
    property var _quits: []             // [{ addrs, pid, name, due }]
    function quit(addrs, name) {
        var byPid = {}, i, c;
        for (i = 0; i < clients.length; i++) {
            c = clients[i];
            if (addrs.indexOf(c.address) < 0) continue;
            if (!byPid[c.pid]) byPid[c.pid] = [];
            byPid[c.pid].push(c.address);
        }
        for (i = 0; i < addrs.length; i++) dispatch("close", addrs[i]);
        var q = _quits.slice();
        for (var pid in byPid) {
            pid = Number(pid);
            if (!(pid > 1) || pid === Quickshell.processId) continue;       // the shell's own windows: close only
            q = q.filter(function (e) { return e.pid !== pid; });
            q.push({ addrs: byPid[pid], before: _addrsOf(pid), pid: pid, name: name || "", due: Date.now() + 5000 });
        }
        _quits = q;
    }
    // `qs ipc call windows quit 0x<address>`: what Quit in the menus does, for one window
    IpcHandler {
        target: "windows"
        enabled: kw.enabled
        function quit(address: string): void { var o = kw._objs[address]; if (o) kw.quit([address], o.appId); }
    }
    function _addrsOf(pid) {
        var out = [];
        for (var i = 0; i < clients.length; i++) if (clients[i].pid === pid) out.push(clients[i].address);
        return out;
    }
    function _stillThere(q) {
        var now = _addrsOf(q.pid);
        return q.addrs.every(function (a) { return now.indexOf(a) >= 0; });
    }
    Timer {
        interval: 500; repeat: true; running: kw._quits.length > 0 && !forceAsk.running
        onTriggered: {
            var keep = [], ask = null, t = Date.now();
            for (var i = 0; i < kw._quits.length; i++) {
                var q = kw._quits[i];
                if (!kw._stillThere(q)) continue;                                                           // it is closing
                if (kw._addrsOf(q.pid).some(function (a) { return q.before.indexOf(a) < 0; })) continue;    // it asks something
                if (t < q.due || ask) { keep.push(q); continue; }
                ask = q;
            }
            kw._quits = keep;
            if (!ask) return;
            forceAsk.target = ask;
            var n = ask.name || "The application";
            forceAsk.command = ["zenity", "--question", "--no-markup", "--default-cancel", "--title", "Force Quit", "--icon", "dialog-warning",
                                "--ok-label", "Force Quit", "--cancel-label", "Cancel",
                                "--text", "\u201c" + n + "\u201d is not responding.\n\nIf you force it to quit, unsaved changes will be lost."];
            forceAsk.running = true;
        }
    }
    Process {
        id: forceAsk
        property var target: null
        onExited: (code, status) => {
            var q = target; target = null;
            // looked up again: the app may have gone (and its pid been reused) while the question was open
            if (code === 0 && q && kw._stillThere(q)) Quickshell.execDetached(["kill", "-9", String(q.pid)]);
        }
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
