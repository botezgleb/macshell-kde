// MacShell KDE port: how far a three / four finger sideways swipe has got, for the Dock (it slides away with the Space, MacDock.qml).
// Loaded into KWin by macshell-kwin-bridge as a declarative script. KWin itself moves the desktops from the very same gesture
// (3 and 4 fingers, the same 0..1 progress; it switches from 0.25 on); this only reports it.
import QtQuick
import org.kde.kwin as KWinComponents

Item {
    id: root
    property bool active: false
    property real last: 0               // > 0: towards the next desktop (fingers to the left)

    function send(s) { call.arguments = [s]; call.call(); }
    function moved(p) { ended.stop(); active = true; last = p; send(p.toFixed(4)); }

    KWinComponents.DBusCall {
        id: call
        service: "org.macshell.KWinBridge"
        path: "/"
        dbusInterface: "org.macshell.KWinBridge"
        method: "Swipe"
    }
    // turning round in mid-swipe cancels one direction and starts the other at once: only report an end when nothing follows
    Timer { id: ended; interval: 1; onTriggered: { root.active = false; root.send("end"); } }

    Instantiator {
        model: [{ f: 3, s: 1 }, { f: 3, s: -1 }, { f: 4, s: 1 }, { f: 4, s: -1 }]
        delegate: KWinComponents.SwipeGestureHandler {
            required property var modelData
            direction: modelData.s > 0 ? KWinComponents.SwipeGestureHandler.Left : KWinComponents.SwipeGestureHandler.Right
            fingerCount: modelData.f
            deviceType: KWinComponents.SwipeGestureHandler.Touchpad
            onProgressChanged: root.moved(modelData.s * progress)
            onActivated: if (root.active) ended.restart()
            onCancelled: if (root.active) ended.restart()
        }
    }
}
