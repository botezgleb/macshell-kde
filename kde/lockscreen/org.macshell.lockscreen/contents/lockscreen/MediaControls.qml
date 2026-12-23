// MacLock's Now Playing: a glass card under the clock; a click on the cover makes it big and turns the blurred cover into
// the background. Players come from Plasma's own MPRIS model.
import QtQuick
import QtQuick.Effects
import org.kde.plasma.private.mpris as Mpris

Item {
    id: mc
    property Item frame
    property var glassTex
    property real u: 1
    property string fam: "Inter"
    property bool big: false
    signal used()
    readonly property bool has: rep.count > 0 && rep.itemAt(0) !== null && rep.itemAt(0).model.track.length > 0
    readonly property string art: has ? String(rep.itemAt(0).model.artUrl || "") : ""
    readonly property bool artMode: big && has && art !== ""
    property real artT: artMode ? 1 : 0
    Behavior on artT { NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
    visible: has
    width: 372 * u
    // without a known length the row with the bar is left out
    readonly property real cut: has && !(rep.itemAt(0).len > 0) ? 24 : 0
    height: (150 - 12 * artT - cut) * u + (width + 24 * u) * artT        // the cover's room above the card

    component Btn: Item {
        id: b
        property string kind
        signal hit()
        width: 40 * mc.u; height: 34 * mc.u
        opacity: enabled ? 1 : 0.35
        scale: tap.pressed ? 0.86 : 1
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }
        Canvas {
            anchors.centerIn: parent; width: 26 * mc.u; height: 20 * mc.u
            property string kind: b.kind
            onKindChanged: requestPaint()
            onPaint: {
                const c = getContext("2d"), w = width, h = height; c.reset(); c.fillStyle = "white"; c.strokeStyle = "white"; c.lineJoin = "round"; c.lineWidth = w * 0.06;
                function tri(x0, x1) { c.beginPath(); c.moveTo(x0, h * 0.18); c.lineTo(x1, h * 0.5); c.lineTo(x0, h * 0.82); c.closePath(); c.fill(); c.stroke(); }
                if (kind === "pause") { c.fillRect(w * 0.27, h * 0.12, w * 0.15, h * 0.76); c.fillRect(w * 0.58, h * 0.12, w * 0.15, h * 0.76); }
                else if (kind === "play") tri(w * 0.3, w * 0.8);
                else if (kind === "next") { tri(w * 0.12, w * 0.48); tri(w * 0.52, w * 0.88); }
                else { tri(w * 0.48, w * 0.12); tri(w * 0.88, w * 0.52); }
            }
        }
        TapHandler { id: tap; onTapped: { mc.used(); b.hit(); } }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
    }

    // The player to show: one that plays, else the first. playerctld only repeats the others (now the browser extension's song, now
    // Chrome's own page title), and the model's multiplexer may follow it, so both are passed over
    readonly property var picked: {
        let best = null;
        for (let i = 0; i < all.count; i++) {
            const it = all.itemAt(i), m = it ? it.model : null;
            if (!m || m.isMultiplexer || !m.container || m.container.objectName === "playerctld" || !m.track) continue;
            if (m.playbackStatus === Mpris.PlaybackStatus.Playing) return m;
            if (!best) best = m;
        }
        return best;
    }
    Repeater { id: all; model: Mpris.Mpris2Model {} delegate: Item { required property var model } }
    Repeater {
        id: rep
        model: mc.picked ? [mc.picked] : []
        delegate: Item {
            id: d
            required property var modelData
            readonly property var model: modelData
            anchors.fill: parent
            readonly property bool playing: model.playbackStatus === Mpris.PlaybackStatus.Playing
            LockPlayerTime { id: time; model: d.model; active: mc.visible && d.playing }
            readonly property real len: time.len          // microseconds, 0 = unknown
            readonly property real pos: time.pos
            function fmt(us) { const s = Math.max(0, Math.floor(us / 1e6)), r = s % 60; return Math.floor(s / 60) + ":" + (r < 10 ? "0" : "") + r; }

            Item {
                id: card
                width: parent.width; height: (150 - 12 * mc.artT - mc.cut) * mc.u
                anchors.bottom: parent.bottom
                LockGlass { anchors.fill: parent; src: mc.glassTex; frame: mc.frame; cornerR: 28 * mc.u; thickness: 26; tint: 0.48; shadowAmt: 0.55 }
                Column {
                    x: (87 - 69 * mc.artT) * mc.u
                    y: 16 * mc.u + (58 * mc.u - height) / 2 * (1 - mc.artT)
                    width: parent.width - x - 18 * mc.u
                    spacing: 2 * mc.u
                    Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: d.model.track; horizontalAlignment: mc.artMode ? Text.AlignHCenter : Text.AlignLeft; color: "white"; font.family: mc.fam; font.pixelSize: 15 * mc.u; font.weight: Font.DemiBold }
                    Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: d.model.artist || d.model.identity; horizontalAlignment: mc.artMode ? Text.AlignHCenter : Text.AlignLeft; color: Qt.rgba(1, 1, 1, 0.66); font.family: mc.fam; font.pixelSize: 13 * mc.u }
                }
                Item {
                    x: 18 * mc.u; width: parent.width - 36 * mc.u; y: (84 - 20 * mc.artT) * mc.u; height: 16 * mc.u
                    visible: d.len > 0
                    Text { id: tl; anchors.verticalCenter: parent.verticalCenter; text: d.fmt(d.pos); color: Qt.rgba(1, 1, 1, 0.6); font.family: mc.fam; font.pixelSize: 11 * mc.u }
                    Text { id: tr; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: "-" + d.fmt(d.len - d.pos); color: Qt.rgba(1, 1, 1, 0.6); font.family: mc.fam; font.pixelSize: 11 * mc.u }
                    Rectangle {
                        id: bar
                        anchors { left: tl.right; right: tr.left; leftMargin: 10 * mc.u; rightMargin: 10 * mc.u; verticalCenter: parent.verticalCenter }
                        height: (seek.containsMouse ? 8 : 5) * mc.u; radius: height / 2; color: Qt.rgba(1, 1, 1, 0.22)
                        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                        Rectangle { height: parent.height; radius: height / 2; width: Math.max(height, parent.width * Math.min(1, d.pos / Math.max(1, d.len))); color: Qt.rgba(1, 1, 1, 0.88) }
                        MouseArea {
                            id: seek
                            anchors.fill: parent; anchors.margins: -6 * mc.u
                            hoverEnabled: true; enabled: d.model.canSeek; cursorShape: Qt.PointingHandCursor
                            onClicked: e => { mc.used(); time.seek(Math.max(0, Math.min(1, (e.x - 6 * mc.u) / bar.width)) * d.len); }
                        }
                    }
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: (106 - 18 * mc.artT - mc.cut) * mc.u; spacing: 14 * mc.u
                    Btn { kind: "prev"; enabled: d.model.canGoPrevious; onHit: d.model.container.Previous() }
                    Btn { kind: d.playing ? "pause" : "play"; enabled: d.model.canControl; onHit: d.model.container.PlayPause() }
                    Btn { kind: "next"; enabled: d.model.canGoNext; onHit: d.model.container.Next() }
                }
            }
            // the cover: 58 px inside the card, or as wide as the card above it
            Item {
                id: cover
                readonly property real r: (11 + 17 * mc.artT) * mc.u
                width: 58 * mc.u + (mc.width - 58 * mc.u) * mc.artT; height: width
                x: 16 * mc.u * (1 - mc.artT)
                y: (card.y + 16 * mc.u) * (1 - mc.artT)
                RectangularShadow { anchors.fill: parent; radius: cover.r; blur: 40 * mc.u; offset.y: 14 * mc.u; color: Qt.rgba(0, 0, 0, 0.55); opacity: mc.artT }
                Rectangle { anchors.fill: parent; radius: cover.r; color: Qt.rgba(1, 1, 1, 0.12) }
                Image {
                    id: img
                    anchors.fill: parent; source: mc.art; asynchronous: true; fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(800, 800); mipmap: true; visible: false
                }
                Rectangle { id: solid; anchors.fill: parent; radius: cover.r; visible: false; layer.enabled: true }
                MultiEffect { anchors.fill: parent; visible: img.status === Image.Ready; source: img; maskEnabled: true; maskSource: solid; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                Text { anchors.centerIn: parent; visible: img.status !== Image.Ready; text: "♪"; color: Qt.rgba(1, 1, 1, 0.6); font.pixelSize: 26 * mc.u }
                TapHandler { onTapped: { mc.used(); if (mc.art !== "") mc.big = !mc.big; } }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }
        }
    }
}
