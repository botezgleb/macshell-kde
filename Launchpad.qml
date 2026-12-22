// Launchpad (classic macOS): full screen over a blurred desktop, a search field on top, the apps in pages of 7 x 5
// big icons, page dots below. Typing searches; Return opens the first hit; ←/→, the wheel or a two-finger swipe turn
// pages; Esc or a click on empty space closes it. Opened by the Dock's "Apps" icon or `qs ipc call launchpad toggle`.
// The app list, icons and launching come from MacBar (appList / iconSrc / launchApp, which also handles Terminal=true).
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: lp
    property var bar: null

    property bool open: false
    property real shown: 0                      // 0..1, animated
    Behavior on shown { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    onOpenChanged: shown = open ? 1 : 0

    function toggle() { open = !open; }
    function show() { open = true; }
    function hide() { open = false; }

    IpcHandler {
        target: "launchpad"
        function toggle(): void { lp.toggle(); }
        function open(): void { lp.show(); }
        function close(): void { lp.hide(); }
    }

    PanelWindow {
        id: win
        screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
        visible: lp.open || lp.shown > 0.001
        color: "transparent"
        anchors { left: true; right: true; top: true; bottom: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "macshell-launchpad"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: lp.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        // KWin blurs the whole desktop behind it
        BackgroundEffect.blurRegion: Region { item: blurArea }

        Item { id: blurArea; anchors.fill: parent; visible: false }

        Item {
            id: root
            anchors.fill: parent
            focus: true
            opacity: lp.shown

            readonly property var apps: {
                var all = lp.bar ? lp.bar.appList : [];
                var q = search.text.trim().toLowerCase();
                if (q === "") return all;
                var out = [];
                for (var i = 0; i < all.length; i++) {
                    var e = all[i];
                    var hay = (e.name + " " + (e.genericName || "") + " " + (e.keywords ? Array.prototype.join.call(e.keywords, " ") : "")).toLowerCase();
                    if (hay.indexOf(q) >= 0) out.push(e);
                }
                // names starting with the query first
                out.sort(function (a, b) {
                    var sa = a.name.toLowerCase().indexOf(q) === 0 ? 0 : 1, sb = b.name.toLowerCase().indexOf(q) === 0 ? 0 : 1;
                    return sa !== sb ? sa - sb : a.name.localeCompare(b.name);
                });
                return out;
            }
            readonly property int cols: 7
            readonly property int rows: 5
            readonly property int perPage: cols * rows
            readonly property int pages: Math.max(1, Math.ceil(apps.length / perPage))
            readonly property real iconSize: Math.round(Math.min(width / 20, height / 11.5))
            onAppsChanged: pager.currentIndex = 0

            function launch(e) {
                if (!e || !lp.bar) return;
                lp.hide();
                lp.bar.launchApp(e);
            }
            function turn(d) {
                var n = Math.max(0, Math.min(pages - 1, pager.currentIndex + d));
                pager.currentIndex = n;
            }

            Connections {
                target: lp
                function onOpenChanged() {
                    if (lp.open) { search.text = ""; pager.positionViewAtIndex(0, ListView.Beginning); pager.currentIndex = 0; search.forceActiveFocus(); }
                }
            }

            Keys.onEscapePressed: lp.hide()
            Keys.onLeftPressed: turn(-1)
            Keys.onRightPressed: turn(1)

            // dimming over the blur
            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0.05, 0.05, 0.07, 0.30)
            }

            // a click on empty space closes it
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: lp.hide()
            }

            // ── search field ──
            Rectangle {
                id: searchBox
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round(parent.height * 0.055)
                width: 240; height: 30; radius: 8
                color: Qt.rgba(1, 1, 1, 0.14)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, search.activeFocus ? 0.30 : 0.18)
                Row {
                    anchors.centerIn: parent
                    spacing: 6
                    visible: search.text === ""
                    Canvas {
                        width: 13; height: 13
                        anchors.verticalCenter: parent.verticalCenter
                        onPaint: {
                            var c = getContext("2d"); c.reset();
                            c.strokeStyle = "rgba(255,255,255,0.75)"; c.lineWidth = 1.6;
                            c.beginPath(); c.arc(5.5, 5.5, 4.3, 0, 2 * Math.PI); c.stroke();
                            c.beginPath(); c.moveTo(8.7, 8.7); c.lineTo(12, 12); c.stroke();
                        }
                    }
                    Text {
                        text: "Search"
                        color: Qt.rgba(1, 1, 1, 0.62)
                        font.family: lp.bar ? lp.bar.fontFamily : "Inter"
                        font.pixelSize: 14
                    }
                }
                TextInput {
                    id: search
                    anchors.fill: parent
                    anchors.leftMargin: 12; anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    horizontalAlignment: TextInput.AlignHCenter
                    color: "white"
                    selectionColor: Qt.rgba(0.04, 0.52, 1, 0.6)
                    font.family: lp.bar ? lp.bar.fontFamily : "Inter"
                    font.pixelSize: 14
                    clip: true
                    cursorDelegate: Rectangle { width: 1.5; color: "white"; visible: search.text !== "" && search.cursorVisible }
                    Keys.onEscapePressed: { if (text !== "") text = ""; else lp.hide(); }
                    Keys.onReturnPressed: if (root.apps.length > 0) root.launch(root.apps[0])
                    Keys.onEnterPressed: if (root.apps.length > 0) root.launch(root.apps[0])
                    Keys.onLeftPressed: (ev) => { if (text === "") root.turn(-1); else ev.accepted = false; }
                    Keys.onRightPressed: (ev) => { if (text === "") root.turn(1); else ev.accepted = false; }
                }
            }

            // ── pages of icons ──
            ListView {
                id: pager
                anchors.left: parent.left
                anchors.right: parent.right
                y: searchBox.y + searchBox.height + Math.round(parent.height * 0.05)
                height: dots.y - y - Math.round(parent.height * 0.03)
                orientation: ListView.Horizontal
                snapMode: ListView.SnapOneItem
                highlightRangeMode: ListView.StrictlyEnforceRange
                highlightMoveDuration: 380
                boundsBehavior: Flickable.StopAtBounds
                interactive: root.pages > 1
                clip: false
                model: root.pages
                // the open animation: icons come in from slightly larger, as in macOS
                scale: 1.08 - 0.08 * lp.shown

                delegate: Item {
                    id: page
                    required property int index
                    width: pager.width
                    height: pager.height
                    readonly property real cellW: Math.round(width * 0.78 / root.cols)
                    readonly property real cellH: Math.floor(height / root.rows)

                    Grid {
                        anchors.horizontalCenter: parent.horizontalCenter
                        columns: root.cols
                        Repeater {
                            model: root.apps.slice(page.index * root.perPage, (page.index + 1) * root.perPage)
                            delegate: Item {
                                id: cell
                                required property var modelData
                                required property int index
                                width: page.cellW
                                height: page.cellH
                                readonly property bool first: page.index === 0 && index === 0 && search.text !== ""

                                Image {
                                    id: icon
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    y: Math.round((parent.height - root.iconSize - 26) / 2)
                                    width: root.iconSize; height: root.iconSize
                                    sourceSize: Qt.size(256, 256)
                                    source: lp.bar ? lp.bar.iconSrc(cell.modelData.icon) : ""
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true; mipmap: true; asynchronous: true
                                    scale: ma.pressed ? 0.92 : 1
                                    opacity: ma.pressed ? 0.75 : 1
                                    Behavior on scale { NumberAnimation { duration: 90 } }
                                }
                                // the first hit of a search (Return opens it)
                                Rectangle {
                                    visible: cell.first
                                    anchors.centerIn: icon
                                    width: icon.width + 18; height: icon.height + 18
                                    radius: 22
                                    color: Qt.rgba(1, 1, 1, 0.16)
                                    z: -1
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: icon.bottom
                                    anchors.topMargin: 8
                                    width: parent.width - 16
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    text: cell.modelData.name
                                    color: "white"
                                    font.family: lp.bar ? lp.bar.fontFamily : "Inter"
                                    font.pixelSize: 13
                                    style: Text.Raised
                                    styleColor: Qt.rgba(0, 0, 0, 0.35)
                                }
                                MouseArea {
                                    id: ma
                                    anchors.centerIn: icon
                                    width: icon.width + 20; height: icon.height + 34
                                    onClicked: root.launch(cell.modelData)
                                }
                            }
                        }
                    }
                }
            }

            Text {
                visible: root.apps.length === 0
                anchors.centerIn: pager
                text: "No Results"
                color: Qt.rgba(1, 1, 1, 0.6)
                font.family: lp.bar ? lp.bar.fontFamily : "Inter"
                font.pixelSize: 22
            }

            // the wheel / a two-finger swipe turns one page per gesture, anywhere on the screen. A full-screen item on
            // top of everything that holds only this handler: clicks go through, wheel events never reach the ListView.
            Item {
                anchors.fill: parent
                // a MouseArea that takes no buttons: it gets the wheel in both directions (a WheelHandler only reacts to one
                // orientation, vertical by default, so sideways swipes never arrived) and lets every click through
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    property real acc: 0
                    property double lastTurn: 0
                    property double lastEvt: 0
                    property bool spent: false        // this gesture already turned a page (its inertia is ignored)
                    onWheel: (ev) => {
                        var now = Date.now();
                        ev.accepted = true;
                        var ax = ev.angleDelta.x, ay = ev.angleDelta.y;
                        // a mouse wheel notch: whole steps of 120 (KWin sends a pixel delta with it too, so that can't tell)
                        var notch = (ax === 0 && ay !== 0 && ay % 120 === 0) || (ay === 0 && ax !== 0 && ax % 120 === 0);
                        if (notch) {
                            if (now - lastTurn < 250) return;
                            root.turn((ay !== 0 ? -ay : -ax) > 0 ? 1 : -1);
                            lastTurn = now; acc = 0;
                            return;
                        }
                        // a touchpad: one page per swipe; a pause ends the swipe (its inertia is ignored until then)
                        if (now - lastEvt > 220) { spent = false; acc = 0; }
                        lastEvt = now;
                        var dx = ev.pixelDelta.x !== 0 || ev.pixelDelta.y !== 0 ? ev.pixelDelta.x : ax / 8;
                        var dy = ev.pixelDelta.x !== 0 || ev.pixelDelta.y !== 0 ? ev.pixelDelta.y : ay / 8;
                        // fingers to the left = next page, as on a Mac, with or without natural scrolling (ev.inverted:
                        // the deltas follow the fingers); vertically it goes like the wheel (scrolling down = next page)
                        var d = Math.abs(dx) > Math.abs(dy) ? (ev.inverted ? -dx : dx) : (ev.inverted ? dy : -dy);
                        if (spent) return;
                        if (acc !== 0 && (acc > 0) !== (d > 0)) acc = 0;
                        acc += d;
                        if (Math.abs(acc) >= 40) { root.turn(acc > 0 ? 1 : -1); acc = 0; lastTurn = now; spent = true; }
                    }
                }
            }

            // ── page dots ──
            Row {
                id: dots
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - Math.round(parent.height * 0.14)
                spacing: 10
                visible: root.pages > 1
                Repeater {
                    model: root.pages
                    delegate: Rectangle {
                        required property int index
                        width: 8; height: 8; radius: 4
                        color: Qt.rgba(1, 1, 1, pager.currentIndex === index ? 0.95 : 0.35)
                        Behavior on color { ColorAnimation { duration: 150 } }
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            onClicked: pager.currentIndex = parent.index
                        }
                    }
                }
            }
        }
    }
}
