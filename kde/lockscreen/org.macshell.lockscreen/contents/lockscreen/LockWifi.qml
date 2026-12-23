// Wi-Fi strength for the lock screen's status icons. NetworkManager's own icon turns into a cable when one is plugged in, so
// the signal is asked for directly: when the screen locks and twice a minute. Loaded through a Loader.
import QtQuick
import org.kde.plasma.plasma5support as P5Support

LockGlyph {
    id: wifi
    property bool present: false
    visible: present
    kind: "wifi"
    level: 0
    readonly property string cmd: "nmcli -t radio wifi; nmcli -t -f IN-USE,SIGNAL dev wifi list --rescan no | grep '^\\*'"
    P5Support.DataSource {
        id: src
        engine: "executable"
        onNewData: (name, d) => {
            disconnectSource(name);
            const l = String(d.stdout || "").trim().split("\n"), s = l.length > 1 ? Number(l[1].split(":")[1]) : 0;
            wifi.present = l[0] === "enabled" || l[0] === "disabled";
            wifi.flag = l[0] === "disabled";
            wifi.level = s > 66 ? 3 : (s > 33 ? 2 : (s > 0 ? 1 : 0));
        }
    }
    Timer { interval: 30000; repeat: true; running: true; triggeredOnStart: true; onTriggered: src.connectSource(wifi.cmd) }
}
