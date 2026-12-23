// The song's time for the player card. Players in general are taken at their word. In a browser on music.apple.com Plasma's extension
// mistakes the looping animated cover for the song, so there Chrome's own player is asked (right once kde/chrome-extension is
// installed: then both name the same song); otherwise the length is unknown (0) and the card shows no bar.
import QtQuick
import org.kde.plasma.plasma5support as P5Support

Item {
    id: pt
    required property var model
    property bool active: false
    readonly property int pid: Number(model.kdePid) || 0            // set by the browser extension only
    readonly property bool playing: active
    property bool known: pid === 0      // asked already
    property bool apple: false
    property real twinLen: 0
    property real twinPos: 0
    property real stamp: 0
    property string twinTrack: ""
    property real now: 0
    readonly property real len: pid === 0 ? Number(model.length) || 0 : (!known ? 0 : (apple ? twinLen : Number(model.length) || 0))
    readonly property real pos: apple ? Math.min(twinLen, twinPos + (playing ? Math.max(0, now - stamp) * 1000 : 0)) : Number(model.position) || 0
    readonly property string dest: "org.mpris.MediaPlayer2.chromium.instance" + pid
    readonly property string rest: " /org/mpris/MediaPlayer2 org.mpris.MediaPlayer2.Player "
    readonly property string cmd: "g='busctl --user --json=short get-property'; $g org.mpris.MediaPlayer2.plasma-browser-integration" + rest + "Metadata; echo; $g " + dest + rest + "Metadata; echo; $g " + dest + rest + "Position"

    function ask() { if (pid > 0) src.connectSource(cmd); }
    function seek(to) {     // microseconds
        if (!apple) { model.container.Seek(Math.round(to - pos)); after.restart(); return; }
        if (!/^\/[A-Za-z0-9_\/]+$/.test(twinTrack)) return;
        src.connectSource("busctl --user call " + dest + rest + "SetPosition ox " + twinTrack + " " + Math.round(to));
        twinPos = to; stamp = now = Date.now();
        after.restart();
    }
    P5Support.DataSource {
        id: src
        engine: "executable"
        onNewData: (name, d) => {
            disconnectSource(name);
            if (name !== pt.cmd) return;
            const l = String(d.stdout || "").split("\n").filter(x => x.trim() !== "").map(x => { try { return JSON.parse(x).data; } catch (e) { return null; } });
            const v = (o, k) => o && o[k] ? o[k].data : "";
            pt.apple = /^https:\/\/(beta\.)?music\.apple\.com\//.test(String(v(l[0], "xesam:url")));
            const same = v(l[1], "xesam:title") !== "" && v(l[1], "xesam:title") === v(l[0], "xesam:title");
            pt.twinLen = same ? Number(v(l[1], "mpris:length")) || 0 : 0;
            pt.twinTrack = same ? String(v(l[1], "mpris:trackid")) : "";
            pt.twinPos = Number(l[2]) || 0;
            pt.stamp = pt.now = Date.now();
            pt.known = true;
        }
    }
    Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: pt.active; property int n: 0
            onTriggered: { pt.now = Date.now(); if (pt.pid === 0 || !pt.apple) pt.model.container.updatePosition(); if (n++ % 3 === 0) pt.ask(); } }
    Timer { id: after; interval: 500; onTriggered: { pt.model.container.updatePosition(); pt.ask(); } }
    readonly property string track: String(model.track)
    onTrackChanged: ask()
    Component.onCompleted: ask()
}
