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

    property QtObject reg: Region { item: kb.target; radius: kb.radius }
    property var inWin: null

    function sync() {
        // (the kdeBlur check lives here, not in `active`: registering changes kdeBlur, which would re-trigger the binding)
        var w = (active && win.kdeBlur !== undefined) ? win : null;
        if (inWin && inWin !== w) {
            var l = inWin.kdeBlur, out = [];
            for (var i = 0; i < l.length; i++) if (l[i] !== reg) out.push(l[i]);
            inWin.kdeBlur = out;
            inWin = null;
        }
        if (w && inWin !== w) {
            w.kdeBlur = w.kdeBlur.concat([reg]);
            inWin = w;
        }
    }
    onActiveChanged: sync()
    onWinChanged: sync()
    Component.onCompleted: sync()
    Component.onDestruction: { if (inWin) { var l = inWin.kdeBlur, out = []; for (var i = 0; i < l.length; i++) if (l[i] !== reg) out.push(l[i]); inWin.kdeBlur = out; } }
}
