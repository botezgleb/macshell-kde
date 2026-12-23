// The status icons at the top right, as on macOS' lock screen: input source, battery with the number inside, Wi-Fi.
import QtQuick
import org.kde.plasma.private.battery as MacBattery
import org.kde.plasma.workspace.components as PW

Row {
    id: st
    property real u: 1
    property string fam
    signal used()
    spacing: 17 * u

    MacBattery.BatteryControlModel { id: battery }

    Item {      // input source: a click switches to the next one
        visible: kb.hasMultipleKeyboardLayouts
        anchors.verticalCenter: parent.verticalCenter
        width: kbRow.width; height: 22 * st.u
        Row {
            id: kbRow
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6 * st.u
            Text {
                anchors.verticalCenter: parent.verticalCenter
                // macOS calls the plain Latin layout "ABC"
                text: /^(us|gb|en)/i.test(kb.layoutNames.shortName) ? "ABC" : String(kb.layoutNames.longName).replace(/\s*\(.*$/, "")
                color: "white"; font.family: st.fam; font.pixelSize: 13.5 * st.u; font.weight: Font.DemiBold
            }
            Canvas {
                id: kbIcon
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(20 * st.u); height: Math.round(14 * st.u)
                onPaint: {
                    const c = getContext("2d"); c.reset(); c.scale(width / 20, height / 14);
                    c.strokeStyle = "white"; c.fillStyle = "white"; c.lineWidth = 1.3;
                    c.beginPath(); c.roundedRect(0.9, 0.9, 18.2, 12.2, 3, 3); c.stroke();
                    for (let r = 0; r < 2; r++) for (let k = 0; k < 6; k++) c.fillRect(3.4 + k * 2.32, 3.4 + r * 2.5, 1.5, 1.5);
                    c.fillRect(5.6, 8.9, 8.8, 1.5);
                }
            }
        }
        PW.KeyboardLayoutSwitcher { id: kb; anchors.fill: parent; onPressed: st.used() }
    }

    Item {      // the filled part is white and the number is cut out of it, as in the menu bar
        visible: battery.hasInternalBatteries
        anchors.verticalCenter: parent.verticalCenter
        width: 29 * st.u; height: 14 * st.u
        readonly property bool low: battery.percent <= 20 && !battery.pluggedIn
        Rectangle {
            id: shell
            width: 26.5 * st.u; height: parent.height; radius: 4.4 * st.u
            color: Qt.rgba(1, 1, 1, 0.45); clip: true
            Rectangle {
                width: parent.width * Math.max(0.12, Math.min(1, battery.percent / 100)); height: parent.height
                topLeftRadius: shell.radius; bottomLeftRadius: shell.radius
                topRightRadius: battery.percent > 96 ? shell.radius : 0; bottomRightRadius: topRightRadius
                color: battery.pluggedIn ? "#34C759" : (parent.parent.low ? "#FF453A" : "white")
            }
            Text {
                anchors.centerIn: parent
                text: battery.percent
                color: battery.pluggedIn || shell.parent.low ? "white" : Qt.rgba(0.10, 0.16, 0.28, 0.95)
                font.family: st.fam; font.pixelSize: 11 * st.u; font.weight: Font.Bold
            }
        }
        Rectangle { anchors { left: shell.right; leftMargin: 1 * st.u; verticalCenter: parent.verticalCenter } width: 1.6 * st.u; height: 5 * st.u; radius: width / 2; color: Qt.rgba(1, 1, 1, 0.6) }
    }

    Loader { source: "LockWifi.qml"; anchors.verticalCenter: parent.verticalCenter; onLoaded: { item.width = Qt.binding(() => 2 * Math.round(9.5 * st.u)); item.height = Qt.binding(() => item.width); } }
}
