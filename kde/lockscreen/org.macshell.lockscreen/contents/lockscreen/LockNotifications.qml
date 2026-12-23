// The unread notifications as MacLock shows them: glass cards with app icon, app name and time, no content.
import QtQuick
import org.kde.kirigami as Kirigami

Column {
    id: col
    required property Item frame
    required property var glassTex
    property var notifs: []
    property real u: 1
    property string fam: "Open Runde"
    signal activated()
    spacing: 8 * u
    property real nowMs: Date.now()
    onNotifsChanged: nowMs = Date.now()
    Timer { interval: 30000; repeat: true; running: col.notifs.length > 0; onTriggered: col.nowMs = Date.now() }
    function age(t) {
        const m = Math.floor((nowMs - t) / 60000);
        return m < 1 ? "now" : (m < 60 ? m + "m ago" : Qt.formatTime(new Date(t), "H:mm"));
    }
    Repeater {
        model: col.notifs.slice(0, 4)
        delegate: Item {
            id: card
            required property var modelData
            width: col.width; height: 62 * col.u
            LockGlass { anchors.fill: parent; src: col.glassTex; frame: col.frame; cornerR: 20 * col.u; thickness: 20; tint: 0.40; shadowAmt: 0.3 }
            Kirigami.Icon {
                x: 14 * col.u; anchors.verticalCenter: parent.verticalCenter
                width: 34 * col.u; height: width
                source: String(card.modelData.icon || "").replace(/^image:\/\/icon\//, "").replace(/\?.*$/, "") || "preferences-system-notifications"
                fallback: "preferences-system-notifications"
            }
            Column {
                x: 60 * col.u; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - 76 * col.u
                Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: card.modelData.app || ""; color: "white"; font.family: col.fam; font.pixelSize: 14 * col.u; font.weight: Font.DemiBold }
                Text { text: "Notification"; color: Qt.rgba(1, 1, 1, 0.72); font.family: col.fam; font.pixelSize: 13 * col.u }
            }
            Text {
                anchors.right: parent.right; anchors.rightMargin: 14 * col.u; y: 13 * col.u
                text: col.age(card.modelData.time || 0); color: Qt.rgba(1, 1, 1, 0.6); font.family: col.fam; font.pixelSize: 12 * col.u
            }
            TapHandler { onTapped: col.activated() }
        }
    }
    Text {
        visible: col.notifs.length > 4
        anchors.horizontalCenter: parent.horizontalCenter
        text: "+" + (col.notifs.length - 4) + " more"
        color: Qt.rgba(1, 1, 1, 0.75); font.family: col.fam; font.pixelSize: 12 * col.u; font.weight: Font.Medium
    }
}
