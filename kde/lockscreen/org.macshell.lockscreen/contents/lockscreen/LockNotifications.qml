// The unread notifications as macOS shows them on the lock screen: one glass card per app, the older ones peeking out
// from under it. Only the app's name and icon, never the text.
import QtQuick
import org.kde.kirigami as Kirigami

Column {
    id: col
    required property Item frame
    required property var glassTex
    property var notifs: []
    property real u: 1
    property string fam
    signal activated()
    spacing: 8 * u
    readonly property var groups: {
        const by = {}, out = [];
        for (const n of notifs) {
            const app = String(n.app || "").replace(/ desktop$/i, "");
            if (!by[app]) { by[app] = { app: app, icon: "", count: 0 }; out.push(by[app]); }
            by[app].count++;
            if (by[app].icon === "") by[app].icon = String(n.icon || "");
        }
        return out;
    }
    function line(g) {
        const chat = /telegram|whatsapp|signal|discord|vesktop|slack|element|messages|viber|skype|teams/i.test(g.app);
        const mail = /mail|thunderbird|outlook|geary|evolution/i.test(g.app);
        const w = chat || mail ? "message" : "notification";
        return g.count > 1 ? "You have " + g.count + " new " + w + "s" : "You have a new " + w;
    }
    Repeater {
        model: col.groups.slice(0, 5)
        delegate: Item {
            id: card
            required property var modelData
            readonly property int under: Math.min(2, modelData.count - 1)
            width: col.width; height: (71 + 8 * under) * col.u
            Repeater {      // the rest of the stack: each one lower, narrower and fainter
                model: card.under
                delegate: Item {
                    required property int index
                    readonly property int k: card.under - index        // the farthest first
                    x: 14 * k * col.u; width: card.width - 2 * x
                    y: (71 + 8 * (k - 1)) * col.u; height: 8 * col.u; clip: true
                    opacity: 1 - 0.25 * (k - 1)
                    Rectangle { x: 0; width: parent.width; y: -40 * col.u; height: 48 * col.u; radius: 18 * col.u; color: Qt.rgba(1, 1, 1, 0.10); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.20) }
                }
            }
            LockGlass { width: parent.width; height: 71 * col.u; src: col.glassTex; frame: col.frame; cornerR: 22 * col.u; thickness: 20; tint: 0.12; shadowAmt: 0.35 }
            Kirigami.Icon {
                x: 14 * col.u; y: 16 * col.u
                width: Math.round(39 * col.u); height: width; roundToIconSize: false
                source: card.modelData.icon.replace(/^image:\/\/icon\//, "").replace(/\?.*$/, "") || card.modelData.app.toLowerCase()
                fallback: "preferences-system-notifications"
            }
            Column {
                x: 66 * col.u; y: (71 * col.u - height) / 2
                width: parent.width - x - 16 * col.u
                spacing: 2 * col.u
                Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: card.modelData.app; color: "white"; font.family: col.fam; font.pixelSize: 14.5 * col.u; font.weight: Font.DemiBold }
                Text { width: parent.width; elide: Text.ElideRight; text: col.line(card.modelData); color: "white"; font.family: col.fam; font.pixelSize: 14.5 * col.u; font.weight: Font.Medium }
            }
            TapHandler { onTapped: col.activated() }
        }
    }
}
