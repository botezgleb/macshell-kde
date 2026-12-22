/*
    MacShell KDE port: macOS-style Mission Control as a KWin QML scene effect.
    Meta+W, or a three/four-finger swipe up (down closes). Built on KWin's own window heap (MCHeap/MCWindow).
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import org.kde.kwin as KWinComponents

KWinComponents.SceneEffect {
    id: effect

    // read by MCHeap / MCWindow (KWin's window heap code expects these on "effect")
    property bool gestureInProgress: false
    property real partialActivationFactor: 0

    property bool activated: false
    // 0..1, animated: the dimming, the Spaces bar
    property real progress: 0
    readonly property int animationDuration: 300

    Behavior on progress {
        enabled: !effect.gestureInProgress
        NumberAnimation { duration: effect.animationDuration; easing.type: Easing.OutCubic }
    }

    delegate: Component { ScreenView {} }

    KWinComponents.ShortcutHandler {
        name: "MacShell Mission Control"
        text: "Mission Control (MacShell)"
        sequence: "Meta+W"
        onActivated: effect.toggle()
    }

    Instantiator {
        model: [3, 4]
        delegate: QtObject {
            required property int modelData
            property var up: KWinComponents.SwipeGestureHandler {
                direction: KWinComponents.SwipeGestureHandler.Up
                fingerCount: modelData
                deviceType: KWinComponents.SwipeGestureHandler.Touchpad
                onProgressChanged: {
                    if (effect.activated || progress <= 0) return;
                    effect.gestureInProgress = true;
                    effect.visible = true;
                    effect.partialActivationFactor = progress;
                    effect.progress = progress;
                }
                onActivated: { effect.gestureInProgress = false; effect.activate(); }
                onCancelled: effect.close()
            }
            property var down: KWinComponents.SwipeGestureHandler {
                direction: KWinComponents.SwipeGestureHandler.Down
                fingerCount: modelData
                deviceType: KWinComponents.SwipeGestureHandler.Touchpad
                onActivated: if (effect.activated) effect.deactivate()
            }
        }
    }

    Timer {
        id: hideTimer
        interval: effect.animationDuration + 30
        onTriggered: effect.visible = false
    }

    function toggle() {
        if (activated) deactivate(); else activate();
    }
    function activate() {
        if (activated) return;
        hideTimer.stop();
        visible = true;
        activated = true;
        partialActivationFactor = 1;
        progress = 1;
    }
    function deactivate() {
        if (!activated) return;
        close();
    }
    function close() {
        activated = false;
        gestureInProgress = false;
        partialActivationFactor = 0;
        progress = 0;
        hideTimer.restart();
    }
}
