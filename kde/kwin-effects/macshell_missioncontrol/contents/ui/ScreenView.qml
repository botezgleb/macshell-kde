/*
    MacShell KDE port: one screen of Mission Control: the wallpaper dimmed, the Spaces bar on top (desktop names;
    hovering it shows the desktops as thumbnails, with "+" to add one), the current desktop's windows spread out.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import org.kde.kwin as KWinComponents

FocusScope {
    id: root
    focus: true

    readonly property QtObject targetScreen: KWinComponents.SceneView.screen
    readonly property real vis: effect.progress
    readonly property real barCollapsed: 44
    readonly property real thumbW: Math.round(width * 0.105)
    readonly property real thumbH: Math.round(thumbW * height / Math.max(1, width))

    Keys.onEscapePressed: effect.deactivate()

    KWinComponents.WindowModel { id: stackModel }


    // MacShell's own surfaces (menu bar, Dock, desktop icons: "quickshell" layer surfaces, skip-switcher to KWin)
    // drawn exactly where they are, never moved by the window layout. Full-screen ones (desktop icons) go under the dimming.
    component ShellSurfaces: Repeater {
        id: rep
        property bool fullscreen
        model: KWinComponents.WindowFilterModel {
            activity: KWinComponents.Workspace.currentActivity
            desktop: KWinComponents.Workspace.currentDesktop
            screenName: root.targetScreen.name
            windowModel: stackModel
            minimizedWindows: false
        }
        delegate: KWinComponents.WindowThumbnail {
            required property QtObject window
            readonly property bool full: window.width >= root.width && window.height >= root.height
            wId: window.internalId
            visible: window.resourceClass === "quickshell" && window.skipSwitcher && full === rep.fullscreen
            x: window.x - root.targetScreen.geometry.x
            y: window.y - root.targetScreen.geometry.y
            width: window.width
            height: window.height
            z: window.stackingOrder
            // the menu bar (and whatever hangs from the top edge) fades out, as in macOS
            opacity: !rep.fullscreen && window.y <= root.targetScreen.geometry.y ? 1 - root.vis : 1
        }
    }

    KWinComponents.DesktopBackground {
        anchors.fill: parent
        outputName: root.targetScreen.name
        desktop: KWinComponents.Workspace.currentDesktop
        activity: KWinComponents.Workspace.currentActivity
    }
    Item { anchors.fill: parent; ShellSurfaces { fullscreen: true } }
    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: 0.30 * root.vis
    }
    Item { anchors.fill: parent; ShellSurfaces { fullscreen: false } }

    // a click on empty space closes it (a click on a window activates that window, which closes it too)
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: effect.deactivate()
    }

    MCHeap {
        id: heap
        anchors.fill: parent
        anchors.topMargin: (spaces.expanded ? root.thumbH + 52 : root.barCollapsed) + 40
        onHeightChanged: Qt.callLater(() => heap.layout.forceLayout())
        anchors.bottomMargin: 110
        anchors.leftMargin: 60
        anchors.rightMargin: 60
        focus: true
        organized: true
        contentLayer: windowLayer
        animationDuration: effect.animationDuration
        model: KWinComponents.WindowFilterModel {
            activity: KWinComponents.Workspace.currentActivity
            desktop: KWinComponents.Workspace.currentDesktop
            screenName: root.targetScreen.name
            windowModel: stackModel
            minimizedWindows: false
            windowType: ~KWinComponents.WindowFilterModel.Dock &
                        ~KWinComponents.WindowFilterModel.Desktop &
                        ~KWinComponents.WindowFilterModel.Notification &
                        ~KWinComponents.WindowFilterModel.CriticalNotification
        }
        onActivated: effect.deactivate()
    }

    // the windows themselves (MCWindow's content), screen-sized at the screen's origin
    Item { id: windowLayer; anchors.fill: parent }

    // ---- Spaces bar
    Item {
        id: spaces
        readonly property bool expanded: barHover.hovered || dropHovers > 0
        property int dropHovers: 0
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width
        height: expanded ? root.thumbH + 52 : root.barCollapsed
        y: -(1 - root.vis) * height
        opacity: root.vis
        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        HoverHandler { id: barHover }

        // the bar's own glass strip
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(1, 1, 1, spaces.expanded ? 0.10 : 0.0)
            Behavior on color { ColorAnimation { duration: 220 } }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Qt.rgba(1, 1, 1, 0.12)
                visible: spaces.expanded
            }
        }

        Row {
            id: tiles
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: spaces.expanded ? 12 : 13
            spacing: spaces.expanded ? 22 : 34
            Behavior on spacing { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

            Repeater {
                model: KWinComponents.VirtualDesktopModel { id: desktopModel }
                delegate: Item {
                    id: tile
                    required property QtObject desktop
                    required property int index
                    readonly property bool current: KWinComponents.Workspace.currentDesktop === desktop
                    readonly property string label: desktop.name && desktop.name.length ? desktop.name : ("Desktop " + (index + 1))
                    width: spaces.expanded ? root.thumbW : nameText.implicitWidth
                    height: spaces.expanded ? root.thumbH + 26 : nameText.implicitHeight
                    Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                    Rectangle {
                        id: frame
                        width: root.thumbW
                        height: root.thumbH
                        anchors.horizontalCenter: parent.horizontalCenter
                        radius: 8
                        color: "black"
                        clip: true
                        visible: opacity > 0
                        opacity: spaces.expanded ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 160 } }

                        KWinComponents.DesktopBackground {
                            anchors.fill: parent
                            outputName: root.targetScreen.name
                            desktop: tile.desktop
                            activity: KWinComponents.Workspace.currentActivity
                        }
                        Repeater {
                            model: KWinComponents.WindowFilterModel {
                                activity: KWinComponents.Workspace.currentActivity
                                desktop: tile.desktop
                                screenName: root.targetScreen.name
                                windowModel: stackModel
                                minimizedWindows: false
                                windowType: ~KWinComponents.WindowFilterModel.Dock &
                                            ~KWinComponents.WindowFilterModel.Desktop &
                                            ~KWinComponents.WindowFilterModel.Notification &
                                            ~KWinComponents.WindowFilterModel.CriticalNotification
                            }
                            delegate: KWinComponents.WindowThumbnail {
                                required property QtObject window
                                readonly property real s: root.thumbW / Math.max(1, root.width)
                                wId: window.internalId
                                visible: !window.skipSwitcher
                                x: (window.x - root.targetScreen.geometry.x) * s
                                y: (window.y - root.targetScreen.geometry.y) * s
                                width: window.width * s
                                height: window.height * s
                                z: window.stackingOrder
                            }
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: "transparent"
                            border.width: tile.current ? 3 : (tileHover.hovered || drop.containsDrag ? 2 : 1)
                            border.color: tile.current ? "white" : Qt.rgba(1, 1, 1, tileHover.hovered || drop.containsDrag ? 0.7 : 0.25)
                            z: 1000
                        }
                        // remove (hover, only when there is more than one desktop)
                        Rectangle {
                            visible: tileHover.hovered && KWinComponents.Workspace.desktops.length > 1
                            width: 20; height: 20; radius: 10
                            x: -4; y: -4; z: 1001
                            color: Qt.rgba(0.25, 0.25, 0.27, 0.95)
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.3)
                            Text { anchors.centerIn: parent; text: "×"; color: "white"; font.pixelSize: 15; font.weight: Font.DemiBold }
                            TapHandler { onTapped: KWinComponents.Workspace.removeDesktop(tile.desktop) }
                        }
                    }

                    Text {
                        id: nameText
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        text: tile.label
                        color: "white"
                        opacity: tile.current ? 1 : 0.78
                        font.pixelSize: 13
                        font.weight: tile.current ? Font.Bold : Font.DemiBold
                        style: Text.Raised
                        styleColor: Qt.rgba(0, 0, 0, 0.35)
                    }

                    HoverHandler { id: tileHover }
                    TapHandler {
                        onTapped: {
                            KWinComponents.Workspace.currentDesktop = tile.desktop;
                            effect.deactivate();
                        }
                    }
                    DropArea {
                        id: drop
                        anchors.fill: parent
                        keys: ["kwin-window"]
                        onEntered: spaces.dropHovers++
                        onExited: spaces.dropHovers--
                        onDropped: (ev) => {
                            spaces.dropHovers = Math.max(0, spaces.dropHovers - 1);
                            ev.action = Qt.MoveAction;
                            ev.accept();
                            ev.source.desktops = [tile.desktop];
                        }
                    }
                }
            }
        }

        // add a desktop
        Rectangle {
            visible: opacity > 0
            opacity: spaces.expanded ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
            anchors.right: parent.right
            anchors.rightMargin: 28
            anchors.top: parent.top
            anchors.topMargin: 12 + (root.thumbH - height) / 2
            width: Math.round(root.thumbH * 0.8)
            height: width
            radius: 10
            color: Qt.rgba(1, 1, 1, addHover.hovered ? 0.22 : 0.12)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.25)
            Text { anchors.centerIn: parent; text: "+"; color: "white"; font.pixelSize: 30; font.weight: Font.Light }
            HoverHandler { id: addHover }
            TapHandler {
                onTapped: KWinComponents.Workspace.createDesktop(KWinComponents.Workspace.desktops.length, "")
            }
        }
    }
}
