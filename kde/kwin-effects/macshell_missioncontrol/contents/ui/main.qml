/*
    MacShell KDE port: macOS-style Mission Control as a KWin QML scene effect.
    Meta+W, the top-left hot corner, or a three/four-finger swipe up (down closes). Built on KWin's own window heap (MCHeap/MCWindow).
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

    // KWin's window heap places every window between where it really is (factor 0) and its Mission Control spot
    // (factor 1); animating the factor is what moves the windows, as in KWin's own Overview
    readonly property bool transitioning: factorAnim.running
    NumberAnimation on partialActivationFactor {
        id: factorAnim
        running: false
        duration: effect.animationDuration
        easing.type: Easing.OutCubic
    }
    function animateTo(v) {
        factorAnim.stop();
        factorAnim.from = partialActivationFactor;
        factorAnim.to = v;
        factorAnim.start();
    }
    Binding { target: effect; property: "progress"; value: effect.partialActivationFactor }

    delegate: Component { ScreenView {} }

    KWinComponents.ShortcutHandler {
        name: "MacShell Mission Control"
        text: "Mission Control (MacShell)"
        sequence: "Meta+W"
        onActivated: effect.toggle()
    }

    // Launchpad (MacShell, Launchpad.qml): pinch with four fingers, as on a Mac (through the bridge's Shortcut)
    KWinComponents.PinchGestureHandler {
        direction: KWinComponents.PinchGestureHandler.Contracting
        fingerCount: 4
        onActivated: launchpadCall.call()
    }
    KWinComponents.DBusCall {
        id: launchpadCall
        service: "org.macshell.KWinBridge"
        path: "/"
        dbusInterface: "org.macshell.KWinBridge"
        method: "Shortcut"
        arguments: ["launchpad"]
    }

    // hot corner: top left, as with KDE's Overview
    KWinComponents.ScreenEdgeHandler {
        mode: KWinComponents.ScreenEdgeHandler.Pointer
        edge: KWinComponents.ScreenEdgeHandler.TopLeftEdge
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
                // follows the fingers; opens fully once the swipe is long enough, else slides back
                onProgressChanged: {
                    if (effect.activated || progress <= 0) return;
                    effect.gestureInProgress = true;
                    effect.visible = true;
                    hideTimer.stop();
                    factorAnim.stop();
                    effect.partialActivationFactor = Math.min(1, progress);
                }
                onActivated: { effect.gestureInProgress = false; effect.activate(); }
                onCancelled: if (!effect.activated) effect.close()
            }
            property var down: KWinComponents.SwipeGestureHandler {
                direction: KWinComponents.SwipeGestureHandler.Down
                fingerCount: modelData
                deviceType: KWinComponents.SwipeGestureHandler.Touchpad
                onProgressChanged: {
                    if (!effect.activated || progress <= 0) return;
                    effect.gestureInProgress = true;
                    factorAnim.stop();
                    effect.partialActivationFactor = Math.max(0, 1 - progress);
                }
                onActivated: { effect.gestureInProgress = false; effect.deactivate(); }
                onCancelled: { effect.gestureInProgress = false; if (effect.activated) effect.animateTo(1); }
            }
        }
    }

    property real simP: 0
    Timer {
        id: hideTimer
        interval: effect.animationDuration + 40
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
        animateTo(1);
    }
    function deactivate() {
        if (!activated) return;
        close();
    }
    function close() {
        activated = false;
        gestureInProgress = false;
        animateTo(0);
        hideTimer.restart();
    }
}
