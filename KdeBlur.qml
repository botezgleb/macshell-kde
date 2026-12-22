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
    readonly property bool active: onKde && enabled && target !== null && target.visible && target.opacity > 0.01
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
            reg = regComp.createObject(w, { item: kb.target, radius: kb.radius });
            if (!reg) return;
            w.kdeBlur = w.kdeBlur.concat([reg]);
            inWin = w;
        }
    }
    onRadiusChanged: if (reg) reg.radius = radius
    onTargetChanged: if (reg) reg.item = target
    onActiveChanged: sync()
    onWinChanged: sync()
    Component.onCompleted: sync()
    Component.onDestruction: drop()
}
