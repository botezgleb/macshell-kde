// What MacShell leaves for the lock screen: its clock settings and the list of unread notifications (app, icon, time;
// never the text). Read with one `cat` when the screen locks and again whenever the list changes; no polling.
import QtQuick
import Qt.labs.folderlistmodel
import QtCore
import org.kde.plasma.plasma5support as P5Support

Item {
    id: data
    property var clockCfg: ({})
    property var notifs: []
    property bool fingerprint: false      // fprintd is installed (KDE offers the fingerprint even without it)
    readonly property string cmd: "cat \"$HOME/.config/macbar/settings.json\" 2>/dev/null; printf '\\n@@\\n'; cat \"$HOME/.cache/macshell/lock-notifs.json\" 2>/dev/null; printf '\\n@@\\n'; ls /usr/share/dbus-1/system-services/net.reactivated.Fprint.service 2>/dev/null"
    function load() { src.disconnectSource(cmd); src.connectSource(cmd); }
    P5Support.DataSource {
        id: src
        engine: "executable"
        onNewData: (name, d) => {
            disconnectSource(name);
            const p = String(d.stdout || "").split("\n@@\n");
            try {
                const s = JSON.parse(p[0]);
                data.clockCfg = { f: s.lockClockFont, w: s.lockClockWeight, m: s.lockClockMaterial, i: s.lockClockIntensity, c: s.lockClockTint, d: s.lockClockDate, use24h: s.use24h };
            } catch (e) {}
            data.fingerprint = String(p[2] || "").trim() !== "";
            try { const n = JSON.parse(p[1]); data.notifs = Array.isArray(n) ? n : []; } catch (e) { data.notifs = []; }
        }
    }
    FolderListModel {
        id: dir
        folder: StandardPaths.writableLocation(StandardPaths.HomeLocation) + "/.cache/macshell"
        nameFilters: ["lock-notifs.json"]
        showDirs: false
        onDataChanged: again.restart()
        onCountChanged: again.restart()
        onStatusChanged: again.restart()
    }
    Timer { id: again; interval: 200; onTriggered: data.load() }
    Component.onCompleted: load()
}
