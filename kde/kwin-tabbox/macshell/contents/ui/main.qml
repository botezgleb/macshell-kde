// MacShell KDE port: KWin's window switcher (Alt+Tab) drawn by MacShell.
// KWin keeps doing the switching (keyboard grab, Alt release, activating the window); this layout draws nothing and
// tells the MacShell bridge what is in the list and which entry is selected, and MacShell shows its own Liquid Glass
// switcher (MacBar.qml kdeSwitcher) with exactly that content.
import QtQuick
import org.kde.kwin as KWin

KWin.TabBoxSwitcher {
    id: tabBox

    // the list as roles. An Instantiator, not a Repeater: TabBoxSwitcher is no Item, and a Repeater without a parent
    // Item never creates its delegates (the list then came through empty and MacShell showed nothing)
    // NB: TabBoxSwitcher's default property is one single `item`: several plain children made KWin drop the whole
    // layout without a word, hence every helper object below is held in a property
    property Instantiator rows: Instantiator {
        model: tabBox.model
        delegate: QtObject {
            readonly property string wid: String(model.windowId)
            readonly property string app: model.desktopName ? String(model.desktopName) : ""
            readonly property string caption: model.caption ? String(model.caption) : ""
        }
        onObjectAdded: send.restart()
        onObjectRemoved: send.restart()
    }

    function items() {
        var out = [];
        for (var i = 0; i < rows.count; i++) {
            var it = rows.objectAt(i);
            if (it) out.push({ id: it.wid.replace(/[{}-]/g, "").toLowerCase(), app: it.app, caption: it.caption });
        }
        return out;
    }

    property QtObject call: KWin.DBusCall {
        service: "org.macshell.KWinBridge"
        path: "/"
        dbusInterface: "org.macshell.KWinBridge"
        method: "Switcher"
    }
    function push() {
        console.log("[macshell tabbox] visible", tabBox.visible, "index", tabBox.currentIndex, "rows", rows.count);
        call.arguments = [JSON.stringify({ open: tabBox.visible, index: tabBox.currentIndex, items: tabBox.visible ? items() : [] })];
        call.call();
    }
    // one message per change burst (opening sets visible, model and index at once)
    property Timer send: Timer { interval: 0; onTriggered: tabBox.push() }
    onVisibleChanged: send.restart()
    onCurrentIndexChanged: send.restart()
}
