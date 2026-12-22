// MacShell KDE port: real background blur for a glass slab, done by KWin.
//
// On Hyprland the glass refracts a backdrop MacShell builds from the wallpaper + live window captures. KWin offers no
// window captures, so on KDE the backdrop is left transparent and the compositor blurs what is really behind the slab
// (ext-background-effect, Quickshell's BackgroundEffect). Put one of these inside a glass item: while the item is
// visible its rounded rectangle is added to its window's `kdeBlur` list, and the window hands that list to KWin:
//
//     PanelWindow {
//         property var kdeBlur: []
//         BackgroundEffect.blurRegion: Region { regions: kdeBlur }
//         ...  LGlass { KdeBlur { radius: cornerR } }
//     }
//
// Windows without a `kdeBlur` property are left alone. Does nothing on Hyprland.

import QtQuick
import Quickshell

Item {
    id: kb
    width: 0; height: 0
    visible: false

    property Item target: parent
    property real radius: 0
    property bool enabled: true

    readonly property bool onKde: !Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
    readonly property var win: QsWindow.window
    // QQuickItem.visible is the EFFECTIVE visibility (all ancestors), so a closed popover drops out by itself
    // opacity of the slab and its nearest ancestors: KWin's blur has no fade, so while a panel fades in from 0 it stays
    // off until the panel is mostly there (a full-strength grey blur under a still invisible panel was a flash on opening)
    readonly property real effOpacity: target === null ? 0 : target.opacity
        * (target.parent ? target.parent.opacity : 1)
        * (target.parent && target.parent.parent ? target.parent.parent.opacity : 1)
        * (target.parent && target.parent.parent && target.parent.parent.parent ? target.parent.parent.parent.opacity : 1)
    readonly property bool active: onKde && enabled && target !== null && target.visible && effOpacity > 0.6
                                   && target.width > 1 && target.height > 1 && win !== null && win !== undefined

    // The Region is created per registration as a child of the WINDOW, not of this item: glass items come and go
    // (Loaders), and a Region destroyed with its item while the window's blur list still pointed at it crashed
    // Quickshell. It is taken out of the list first and only destroyed a moment later.
    Component { id: regComp; Region {} }
    property var reg: null
    property var inWin: null

    function drop() {
        if (!inWin) return;
        var r = reg, w = inWin;
        inWin = null; reg = null;
        try {
            var l = w.kdeBlur, out = [];
            for (var i = 0; i < l.length; i++) if (l[i] !== r) out.push(l[i]);
            w.kdeBlur = out;
        } catch (e) {}
        if (r) { try { r.item = null; r.destroy(1000); } catch (e2) {} }
    }
    function sync() {
        // (the kdeBlur check lives here, not in `active`: registering changes kdeBlur, which would re-trigger the binding)
        var w = (active && win && win.kdeBlur !== undefined) ? win : null;
        if (inWin && inWin !== w) drop();
        if (w && inWin !== w) {
            // explicit window coordinates, not `item:` (a Region following an item ignored its ancestors' scale: the
            // Control Center is drawn scaled around its top-right corner, so every tile's blur sat beside the tile and
            // showed as a grey "shadow" offset from it)
            reg = regComp.createObject(w, { radius: kb.radius });
            if (!reg) return;
            place();
            w.kdeBlur = w.kdeBlur.concat([reg]);
            inWin = w;
        }
    }
    // the slab's real rectangle in its window (mapToItem(null) includes every ancestor's position AND scale)
    function place() {
        if (!reg || !target) return;
        var p = target.mapToItem(null, 0, 0), q = target.mapToItem(null, target.width, target.height);
        var x = Math.round(Math.min(p.x, q.x)), y = Math.round(Math.min(p.y, q.y));
        var w2 = Math.round(Math.abs(q.x - p.x)), h2 = Math.round(Math.abs(q.y - p.y));
        var r = Math.round(radius * (target.width > 0 ? w2 / target.width : 1));
        if (reg.x !== x) reg.x = x;
        if (reg.y !== y) reg.y = y;
        if (reg.width !== w2) reg.width = w2;
        if (reg.height !== h2) reg.height = h2;
        if (reg.radius !== r) reg.radius = r;
    }
    // ancestors move and scale without telling this item (popover animations): follow them while registered
    Timer { interval: 50; repeat: true; running: kb.inWin !== null; onTriggered: kb.place() }
    onRadiusChanged: place()
    onTargetChanged: place()
    onActiveChanged: sync()
    onWinChanged: sync()
    Component.onCompleted: sync()
    Component.onDestruction: drop()
}
