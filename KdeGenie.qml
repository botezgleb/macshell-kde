// KDE port: tells KWin where each window's place in the Dock is, so the Genie effect (Magic Lamp) goes into the Dock and comes
// out of it again (without this KWin only knows "nowhere" and the window flew to the top left corner).
// A minimized window → its own tile; any other window → the place where its tile is going to appear (the Dock grows by it), or
// its app's icon when the Dock shows no window tiles. The places are the Dock's at rest: magnification and hiding don't matter.
// Loaded only on KDE (org.kde.taskmanager comes with Plasma).
import QtQuick
import org.kde.taskmanager as TM

Item {
    id: g
    required property var root          // the Dock (MacDock)
    required property real refLeft      // left edge of the icon row at rest, in this item
    anchors.fill: parent

    TM.TasksModel {
        id: tm
        groupMode: TM.TasksModel.GroupDisabled
        filterByVirtualDesktop: false; filterByActivity: false; filterByScreen: false
        onCountChanged: soon.restart()
        onDataChanged: soon.restart()
    }
    Connections {
        target: g.root
        function onItemsChanged() { soon.restart(); }
        function onIconSizeChanged() { soon.restart(); }
        function onSpacingChanged() { soon.restart(); }
    }
    onRefLeftChanged: soon.restart()
    onHeightChanged: soon.restart()
    // a little later on purpose: the place must not move while a window is still flying to it
    Timer { id: soon; interval: 450; running: true; onTriggered: g.publish() }

    Item { id: spot; width: g.root.iconSize; height: g.root.iconSize; y: g.height - g.root.margin - g.root.bottomPad - height }

    function publish() {
        var d = root, step = d.iconSize + d.spacing, sepStep = d.sepWidth + d.spacing;
        var its = d.items || [], tiles = {}, icons = {}, last = null, apps = null, i, it;
        function left(o) { return refLeft + o.nA * step + o.nS * sepStep; }
        for (i = 0; i < its.length; i++) {
            it = its[i];
            if (it.leaving) continue;
            if (it.kind === "win" && it.tl) { tiles[String(it.tl.address)] = left(it); last = it; }
            else if (it.kind === "app" && it.special === "apps") apps = it;
            else if (it.kind === "app" && !it.special) icons[it.key] = left(it);
        }
        // the row is centred: a new tile (and, for the first one, its separator) pushes everything before it left by half its width
        var next = last ? left(last) + step - step / 2 : (apps ? left(apps) - (step + sepStep) / 2 : width / 2);
        for (i = 0; i < tm.count; i++) {
            var ix = tm.index(i, 0);
            var ids = tm.data(ix, TM.AbstractTasksModel.WinIdList);
            if (!ids || ids.length === 0) continue;
            var a = "0x" + String(ids[0]).replace(/[{}-]/g, "");
            var x = tiles[a];
            if (x === undefined && !d.showThumbs) x = icons[d.kdeKeyOf(a)];
            spot.x = Math.round(x !== undefined ? x : next);
            tm.requestPublishDelegateGeometry(ix, Qt.rect(spot.x, spot.y, spot.width, spot.height), spot);
        }
    }
}
