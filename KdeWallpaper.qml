import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// KDE port: the desktop wallpaper as KWin's DESKTOP window.
//
// awww draws the wallpaper on Hyprland, but KWin only knows a layer surface is the desktop by its namespace ("desktop"),
// and awww always names its surface "awww-daemon...". So Overview / Present Windows treated it as an ordinary surface:
// the wallpaper showed while the effect animated in, then was hidden (black), and came back on close — the background
// "blinked". This window shows the same picture (whatever the picker / awww set) under the namespace KWin expects, above
// awww on the background layer, and cross-fades when the wallpaper changes.
Scope {
    id: kw
    property var bar: null          // MacBar: wallpaperFor(screenName) is the picture on that screen
    property bool enabled: true

    // KDE's lock screen (also what shows after sleep) gets the same picture: kscreenlockerrc's image wallpaper
    readonly property string lockPath: {
        if (!bar || !enabled) return "";
        var sc = Quickshell.screens;
        return sc && sc.length ? bar.wallpaperFor(sc[0].name) : "";
    }
    onLockPathChanged: lockT.restart()
    Timer {
        id: lockT
        interval: 1500
        onTriggered: {
            var p = kw.lockPath;
            if (p === "" || p.indexOf("/") < 0) return;
            var u = p.indexOf("file://") === 0 ? p : "file://" + p;
            var g = "--group Greeter --group Wallpaper --group org.kde.image --group General";
            lockProc.command = ["sh", "-c",
                'f=kscreenlockerrc; w="kwriteconfig6 --file $f"; ' +
                '$w --group Greeter --key WallpaperPlugin org.kde.image && ' +
                '$w ' + g + ' --key Image "$1" && $w ' + g + ' --key PreviewImage "$1"', "sh", u];
            lockProc.running = true;
        }
    }
    Process { id: lockProc }

    Variants {
        model: kw.enabled ? Quickshell.screens : []
        PanelWindow {
            id: dw
            required property var modelData
            screen: modelData
            // an animated (video) wallpaper is drawn by mpvpaper on the same layer: step aside for it
            visible: !(kw.bar && kw.bar.wallpaperVideo !== "")
            anchors { left: true; right: true; top: true; bottom: true }
            exclusionMode: ExclusionMode.Ignore
            color: "#000000"
            WlrLayershell.namespace: "desktop"
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            readonly property string path: kw.bar ? kw.bar.wallpaperFor(modelData.name) : ""
            readonly property url src: path === "" ? "" : (path.indexOf("file://") === 0 ? path : "file://" + path)

            // two layers: the new picture loads in the back one, then fades in over the old one
            property int front: 0
            function show(u) {
                var next = front === 0 ? b : a;
                if (next.source === u && next.status === Image.Ready) { front = (next === a) ? 0 : 1; return; }
                next.source = u;
            }
            onSrcChanged: show(src)
            Component.onCompleted: if (src !== "") a.source = src

            Image {
                id: a
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                sourceSize: Qt.size(dw.width * 1.0, dw.height * 1.0)
                opacity: dw.front === 0 ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.InOutQuad } }
                onStatusChanged: if (status === Image.Ready && source === dw.src) dw.front = 0
            }
            Image {
                id: b
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                sourceSize: Qt.size(dw.width * 1.0, dw.height * 1.0)
                opacity: dw.front === 1 ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.InOutQuad } }
                onStatusChanged: if (status === Image.Ready && source === dw.src) dw.front = 1
            }
        }
    }
}
