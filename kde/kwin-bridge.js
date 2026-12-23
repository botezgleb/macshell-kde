// MacShell KDE port: KWin side of the window bridge.
// Loaded into KWin by macshell-kwin-bridge (Python). On every window / desktop / screen change it sends the
// whole state as JSON to org.macshell.KWinBridge.Update. The JSON is shaped like `hyprctl -j clients / monitors`
// so MacShell can read it without knowing it runs on KWin.

const SVC = "org.macshell.KWinBridge", OBJ = "/", IFACE = "org.macshell.KWinBridge";
const SPACE_MARK = "\u2003";      // full-screen Spaces: an em space at the end of a desktop name (invisible) marks it

function hex(w) { return "0x" + w.internalId.toString().replace(/[{}-]/g, ""); }

function listed(w) {
    if (!w || w.deleted) return false;
    if (!(w.normalWindow || w.dialog)) return false;
    if (w.skipTaskbar) return false;
    return true;
}

function deskIndex(w) {
    const ds = workspace.desktops;
    if (w.onAllDesktops || !w.desktops || w.desktops.length === 0) return ds.indexOf(workspace.currentDesktop) + 1;
    return ds.indexOf(w.desktops[0]) + 1;
}

function screenIndex(out) { return workspace.screens.indexOf(out); }

function isMax(w) {
    try {
        const a = workspace.clientArea(KWin.MaximizeArea, w), g = w.frameGeometry;
        return Math.abs(g.x - a.x) < 2 && Math.abs(g.y - a.y) < 2 && Math.abs(g.width - a.width) < 2 && Math.abs(g.height - a.height) < 2;
    } catch (e) { return false; }
}

let focusOrder = [];   // window hex ids, most recent first

function client(w) {
    const g = w.frameGeometry, id = hex(w), d = deskIndex(w), fo = focusOrder.indexOf(id);
    return {
        address: id,
        mapped: true,
        hidden: !!w.minimized,
        at: [Math.round(g.x), Math.round(g.y)],
        size: [Math.round(g.width), Math.round(g.height)],
        workspace: { id: d, name: String(d) },
        floating: true,
        pseudo: false,
        monitor: screenIndex(w.output),
        "class": w.desktopFileName || w.resourceClass || "",
        title: w.caption || "",
        initialClass: w.resourceClass || "",
        initialTitle: w.caption || "",
        pid: w.pid,
        xwayland: !!w.x11,
        pinned: !!w.onAllDesktops,
        fullscreen: w.fullScreen ? 2 : (isMax(w) ? 1 : 0),
        fullscreenClient: w.fullScreen ? 2 : 0,
        focusHistoryID: fo < 0 ? 999 : fo,
        // extras for the Toplevel stand-in
        minimized: !!w.minimized,
        desktopFile: w.desktopFileName || ""
    };
}

function monitors() {
    const out = [], ds = workspace.desktops, cur = ds.indexOf(workspace.currentDesktop) + 1, act = workspace.activeScreen;
    const ss = workspace.screens;
    for (let i = 0; i < ss.length; i++) {
        const s = ss[i], g = s.geometry, sc = s.devicePixelRatio || 1;
        out.push({
            id: i, name: s.name, description: (s.manufacturer || "") + " " + (s.model || ""),
            make: s.manufacturer || "", model: s.model || "",
            // Hyprland reports monitor sizes in physical pixels and positions in logical ones
            x: Math.round(g.x), y: Math.round(g.y),
            width: Math.round(g.width * sc), height: Math.round(g.height * sc),
            scale: sc, transform: 0, focused: s === act, disabled: false,
            activeWorkspace: { id: cur, name: String(cur) },
            specialWorkspace: { id: 0, name: "" },
            reserved: [0, 0, 0, 0], refreshRate: 60
        });
    }
    return out;
}

function workspaces() {
    const ds = workspace.desktops, out = [];
    for (let i = 0; i < ds.length; i++) {
        let n = 0;
        const wl = workspace.windowList();
        for (let j = 0; j < wl.length; j++) if (listed(wl[j]) && deskIndex(wl[j]) === i + 1) n++;
        out.push({ id: i + 1, name: String(ds[i].name || String(i + 1)).replace(SPACE_MARK, ""), monitor: "", windows: n, space: isSpace(ds[i]) });
    }
    return out;
}

let queued = false;
function send() {
    const wl = workspace.windowList(), cl = [];
    for (let i = 0; i < wl.length; i++) if (listed(wl[i])) cl.push(client(wl[i]));
    const a = workspace.activeWindow;
    const state = {
        clients: cl,
        monitors: monitors(),
        workspaces: workspaces(),
        active: (a && listed(a)) ? hex(a) : "",
        desktop: workspace.desktops.indexOf(workspace.currentDesktop) + 1
    };
    callDBus(SVC, OBJ, IFACE, "Update", JSON.stringify(state));
}

// This runs inside the compositor: while a window is dragged or resized, frameGeometryChanged fires every frame.
// Sending the whole state each time cost KWin frame time (stutter), so during an interactive move / resize it is
// sent at most every 150 ms, and once more when the window is let go.
let lastGeo = 0;
function geoChanged(w) {
    if (w.move || w.resize) {
        const now = Date.now();
        if (now - lastGeo < 150) return;
        lastGeo = now;
    }
    send();
}

function hook(w) {
    if (!w) return;
    const s = send;
    w.captionChanged.connect(s);
    w.minimizedChanged.connect(s);
    w.fullScreenChanged.connect(s);
    w.frameGeometryChanged.connect(function () { geoChanged(w); });
    if (w.interactiveMoveResizeFinished) w.interactiveMoveResizeFinished.connect(s);
    w.desktopsChanged.connect(s);
    w.outputChanged.connect(s);
    if (w.desktopFileNameChanged) w.desktopFileNameChanged.connect(s);
    if (w.skipTaskbarChanged) w.skipTaskbarChanged.connect(s);
}

// ── macOS full-screen Spaces ──
// The green button does not maximize: the window gets a virtual desktop of its own, right after the one it
// came from, and goes full screen there. Leaving full screen (or closing the window) brings it back to its desktop
// and removes that Space. A double click on the title bar, dragging to the top edge and the keyboard only zoom the window:
// it fills the room between the menu bar and the Dock on the same desktop. Windows that go full screen by themselves (F11, games) are left alone.
// Spaces are desktops named with SPACE_MARK, so they are found again if this script is reloaded.
let spaces = {};                    // window hex id -> { desk, home }
let spaceBusy = false;              // we are changing a window ourselves: ignore the signals that causes
let spacePending = {};              // window hex id -> { zoomed }: its maximize / restore is about to become a Space
let bornAt = {};                    // window hex id -> when it appeared (apps that open maximized are not sent to a Space)

function isSpace(d) { return !!d && String(d.name || "").endsWith(SPACE_MARK); }
function spaceEligible(w) {
    return listed(w) && w.normalWindow && w.fullScreenable && !w.onAllDesktops && !w.transient;
}
function dropSpaceDesk(d) {
    if (!d || workspace.desktops.indexOf(d) < 0) return;
    const wl = workspace.windowList();
    for (let i = 0; i < wl.length; i++) {
        const o = wl[i];
        if (listed(o) && !o.onAllDesktops && o.desktops && o.desktops.indexOf(d) >= 0) return;   // still holds a window
    }
    workspace.removeDesktop(d);
}
function enterSpace(w) {
    const id = hex(w);
    if (spaces[id] || !spaceEligible(w)) return;
    const home = (w.desktops && w.desktops.length) ? w.desktops[0] : workspace.currentDesktop;
    const pos = workspace.desktops.indexOf(home) + 1;
    spaceBusy = true;
    try {
        workspace.createDesktop(pos, (w.caption || w.resourceClass || "Full Screen").substring(0, 40) + SPACE_MARK);
        const d = workspace.desktops[pos];
        spaces[id] = { desk: d, home: home };
        w.desktops = [d];
        w.fullScreen = true;
        workspace.currentDesktop = d;
        workspace.activeWindow = w;
    } finally { spaceBusy = false; }
    send();
}
function leaveSpace(w, closing) {
    const id = hex(w), sp = spaces[id];
    if (!sp) return;
    delete spaces[id];
    spaceBusy = true;
    try {
        const home = workspace.desktops.indexOf(sp.home) >= 0 ? sp.home : workspace.desktops[0];
        if (!closing) {
            if (w.fullScreen) w.fullScreen = false;
            w.desktops = [home];
        }
        if (workspace.currentDesktop === sp.desk) workspace.currentDesktop = home;
        if (!closing) workspace.activeWindow = w;
        dropSpaceDesk(sp.desk);
    } finally { spaceBusy = false; }
    send();
}
function toggleSpace(w) {
    if (!w) return;
    if (spaces[hex(w)]) leaveSpace(w, false); else enterSpace(w);
}
// Every way to maximize looks the same to KWin, so the green button is told by the pointer being on it: third button from the
// left, 59-73 px in with KWin's own title bar, 68-96 px in apps that draw theirs (GTK, Chrome).
function onGreenButton(w) {
    if (w.move || w.resize) return false;
    const p = workspace.cursorPos, f = w.frameGeometry, c = w.clientGeometry;
    const x = p.x - f.x, y = p.y - f.y, bar = c.y - f.y;
    return bar > 4 ? (x >= 54 && x <= 78 && y >= 0 && y <= bar) : (x >= 62 && x <= 97 && y >= 0 && y <= 48);
}
function hookSpace(w) {
    if (!w) return;
    // KWin 6: maximizedAboutToChange(mode) fires before the window changes size; 3 = maximized both ways
    w.maximizedAboutToChange.connect(function (mode) {
        const id = hex(w);
        delete spacePending[id];
        if (spaceBusy || (mode !== 3 && mode !== 0) || !spaceEligible(w) || spaces[id]) return;
        if (bornAt[id] && Date.now() - bornAt[id] < 2000) return;
        if (onGreenButton(w)) spacePending[id] = { zoomed: mode === 0 };
    });
    w.maximizedChanged.connect(function () {
        const id = hex(w);
        const was = spacePending[id];
        if (!was) return;
        delete spacePending[id];
        spaceBusy = true;
        // back to how it was before the click, so it returns from the Space at that size
        try { w.setMaximize(was.zoomed, was.zoomed); } finally { spaceBusy = false; }
        enterSpace(w);
    });
    w.fullScreenChanged.connect(function () {
        if (!spaceBusy && !w.fullScreen && spaces[hex(w)]) leaveSpace(w, false);
    });
    w.desktopsChanged.connect(function () {
        const sp = spaces[hex(w)];
        if (spaceBusy || !sp) return;
        if (!w.desktops || w.desktops.indexOf(sp.desk) < 0) {       // moved to another desktop by hand: the Space goes
            delete spaces[hex(w)];
            if (w.fullScreen) { spaceBusy = true; try { w.fullScreen = false; } finally { spaceBusy = false; } }
            dropSpaceDesk(sp.desk);
        }
    });
}
// after a reload: adopt the Spaces that still hold their full-screen window, drop the empty ones
(function () {
    const ds = workspace.desktops.slice(), wl = workspace.windowList();
    for (let i = 0; i < ds.length; i++) {
        if (!isSpace(ds[i])) continue;
        let owner = null;
        for (let j = 0; j < wl.length; j++)
            if (listed(wl[j]) && wl[j].fullScreen && wl[j].desktops && wl[j].desktops.indexOf(ds[i]) >= 0) { owner = wl[j]; break; }
        if (owner) {
            let home = null;
            for (let k = i - 1; k >= 0; k--) if (!isSpace(ds[k])) { home = ds[k]; break; }
            spaces[hex(owner)] = { desk: ds[i], home: home || workspace.desktops[0] };
        } else dropSpaceDesk(ds[i]);
    }
})();
// Ctrl+Meta+F (macOS Ctrl+Cmd+F): into / out of a full-screen Space
// No key of its own: the bar's Window > Zoom runs it (macshell-kwin-bridge). Plain maximize, never a Space.
registerShortcut("MacShell zoom", "MacShell: Zoom window", "", function () {
    const w = workspace.activeWindow;
    if (!w || !w.maximizable || w.fullScreen) return;
    const full = w.maximizeMode === 3;
    spaceBusy = true;
    try { w.setMaximize(!full, !full); } finally { spaceBusy = false; }
});
registerShortcut("MacShell fullscreen space", "MacShell: Enter / exit full screen (own desktop)", "Ctrl+Meta+F", function () {
    toggleSpace(workspace.activeWindow);
});

workspace.windowAdded.connect(function (w) { if (w) bornAt[hex(w)] = Date.now(); hook(w); hookSpace(w); send(); });
workspace.windowRemoved.connect(function (w) {
    const id = hex(w), i = focusOrder.indexOf(id);
    if (i >= 0) focusOrder.splice(i, 1);
    if (spaces[id]) leaveSpace(w, true);
    delete bornAt[id]; delete spacePending[id];
    send();
});
workspace.windowActivated.connect(function (w) {
    if (w) {
        const id = hex(w), i = focusOrder.indexOf(id);
        if (i >= 0) focusOrder.splice(i, 1);
        focusOrder.unshift(id);
    }
    send();
});
workspace.currentDesktopChanged.connect(send);
workspace.desktopsChanged.connect(send);
workspace.screensChanged.connect(send);

const all = workspace.windowList();
for (let i = 0; i < all.length; i++) { hook(all[i]); hookSpace(all[i]); }
if (workspace.activeWindow) focusOrder.unshift(hex(workspace.activeWindow));
send();

// MacShell's own keybinds (Hyprland config upstream): only while this script is loaded, i.e. in the MacShell session.
// Meta+Space stays the keyboard-layout switch, Alt+Tab KWin's switcher, Print Spectacle, Meta+L KDE's lock screen.
function macShortcut(name, text, keys) {
    registerShortcut("MacShell " + name, "MacShell: " + text, keys, function () {
        callDBus("org.macshell.KWinBridge", "/", "org.macshell.KWinBridge", "Shortcut", name);
    });
}
macShortcut("settings", "System Settings", "Meta+Z");
macShortcut("clipboard", "Clipboard history", "Meta+V");
macShortcut("emoji", "Emoji picker", "Meta+.");
macShortcut("wallpapers", "Wallpaper picker", "Ctrl+Alt+W");
// macOS: Cmd+Shift+3 = whole screen, Cmd+Shift+4 = drag a region (saved on the Desktop + copied)
macShortcut("shot-screen", "Screenshot of the screen", "Meta+Shift+3");
macShortcut("shot-region", "Screenshot of a region", "Meta+Shift+4");
// the same keys as some layouts report them (Shift+3 = "#", Shift+4 = "$")
function macAlias(name, text, keys) {
    registerShortcut("MacShell " + name + " (alt)", "MacShell: " + text + " (alt)", keys, function () {
        callDBus("org.macshell.KWinBridge", "/", "org.macshell.KWinBridge", "Shortcut", name);
    });
}
macAlias("shot-screen", "Screenshot of the screen", "Meta+#");
macAlias("shot-region", "Screenshot of a region", "Meta+$");
// macOS Cmd+Shift+5: start / stop screen recording
macShortcut("record", "Start / stop screen recording", "Meta+Shift+5");
macAlias("record", "Start / stop screen recording", "Meta+%");
