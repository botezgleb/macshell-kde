// MacLock's clock for KDE's greeter: the digits are a mask, glasstext.frag refracts the wallpaper through them.
// Ported from MacLock's LockScreen.qml (0-ss/MacShell, MIT).
import QtQuick
import QtQuick.Effects

Item {
    id: clock
    required property Item frame          // the whole screen
    required property var glassTex        // blurred wallpaper (ShaderEffectSource)
    property var cfg: ({})                // MacShell's lock clock settings: f w m i c d use24h
    property real u: 1
    property string fam: "Inter"
    property real squash: 0               // 0 … 1: gives way to the big album cover
    property Item shadow: Item {}         // WallpaperFader (Breeze) wants one
    property date now: new Date()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: clock.now = new Date() }

    readonly property string cf: ["rounded", "serif", "inter"].indexOf(cfg.f) >= 0 ? cfg.f : "rounded"
    readonly property string family: {
        const want = cf === "serif" ? "Noto Serif Display" : (cf === "rounded" ? "Nunito" : "SF Pro Display");
        return want !== "" && Qt.fontFamilies().indexOf(want) >= 0 ? want : fam;
    }
    readonly property int weight: typeof cfg.w === "number" ? Math.max(100, Math.min(1000, cfg.w)) : 680
    readonly property bool glass: cfg.m !== "solid"
    readonly property real intensity: typeof cfg.i === "number" ? Math.max(0, Math.min(1, cfg.i)) : 0.6
    readonly property color tint: typeof cfg.c === "string" && cfg.c !== "" ? cfg.c : "#FFFFFF"
    readonly property bool sf: family === "SF Pro Display"      // macOS' own size and place, measured on a photo
    readonly property real px: (sf ? 146 : cf === "serif" ? 168 : 176) * (weight < 330 ? 1.12 : 1) * (1 - 0.46 * squash) * u
    // the light on the glass follows the pointer; it rests at the top left
    property point pointer: Qt.point(-1, -1)
    readonly property point light: {
        if (pointer.x < 0 || !frame) return Qt.point(-0.6, -0.8);
        const dx = pointer.x - frame.width / 2, dy = pointer.y - (y + height / 2), l = Math.sqrt(dx * dx + dy * dy) || 1;
        return Qt.point(dx / l, Math.min(-0.25, dy / l));
    }

    readonly property bool us: /^en/.test(Qt.locale().name)      // "Wed Dec 23", as macOS writes it

    width: Math.max(dateTxt.implicitWidth, timeItem.width)
    height: timeItem.y + timeItem.height

    Text {
        id: dateTxt
        anchors.horizontalCenter: parent.horizontalCenter
        text: Qt.locale().toString(clock.now, clock.cfg.d === "short" ? (clock.us ? "ddd MMM d" : "ddd d MMM") : (clock.us ? "dddd, MMMM d" : "dddd, d MMMM"))
        color: Qt.rgba(1, 1, 1, 0.92)
        font.family: clock.cf === "serif" ? clock.family : clock.fam
        font.pixelSize: (clock.sf ? 30 : 25) * clock.u; font.weight: Font.DemiBold
        layer.enabled: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.6; shadowOpacity: 0.3; shadowVerticalOffset: 1 }
    }
    Item {
        id: timeItem
        y: dateTxt.height - (clock.sf ? 17 : 14) * clock.u
        anchors.horizontalCenter: parent.horizontalCenter
        width: timeTxt.implicitWidth + 40
        height: timeTxt.implicitHeight
        readonly property real mp: Math.max(48 * clock.u, clock.px * 0.5)     // room around the digits for the refraction
        MorphText {
            id: timeTxt
            anchors.centerIn: parent
            horizontalAlignment: Text.AlignHCenter
            duration: 560; useBlur: false; animateWidth: false; stretch: false
            scaleIn: 1.03; scaleOut: 0.97
            text: clock.cfg.use24h === false ? ((clock.now.getHours() % 12) || 12) + Qt.formatTime(clock.now, ":mm") : Qt.formatTime(clock.now, "H:mm")
            color: "white"
            font.family: clock.family; font.pixelSize: clock.px; font.weight: clock.sf ? 100 * Math.round(clock.weight / 100) : Font.Bold
            font.variableAxes: clock.sf ? ({}) : ({ "wght": clock.weight })
            font.letterSpacing: clock.sf ? 0 : (clock.weight < 330 ? 0 : -1.5) * clock.u
            renderType: Text.QtRendering
            visible: false
        }
        ShaderEffectSource {
            id: maskRaw
            sourceItem: timeTxt; hideSource: true; visible: false; smooth: true
            sourceRect: Qt.rect(-timeItem.mp, -timeItem.mp, timeTxt.width + 2 * timeItem.mp, timeTxt.height + 2 * timeItem.mp)
        }
        MultiEffect {
            id: maskFx
            width: maskRaw.sourceRect.width; height: maskRaw.sourceRect.height
            source: maskRaw
            blurEnabled: true; blurMax: 48; blur: timeTxt.morphBlur
            autoPaddingEnabled: false; visible: false
        }
        ShaderEffectSource { id: mask; sourceItem: maskFx; visible: false; smooth: true }
        MultiEffect {
            id: heightFx
            width: maskFx.width; height: maskFx.height
            source: mask
            blurEnabled: true; blurMax: 16
            blur: Math.max(0.12, Math.min(0.6, clock.px * (clock.weight < 330 ? 0.02 : 0.04) / 16))
            autoPaddingEnabled: false; visible: false
        }
        ShaderEffectSource { id: hmap; sourceItem: heightFx; visible: false; smooth: true }
        MultiEffect {
            x: timeTxt.x - timeItem.mp; y: timeTxt.y - timeItem.mp + 8 * clock.u
            width: maskFx.width; height: maskFx.height
            source: mask
            blurEnabled: true; blurMax: 64; blur: 1
            colorization: 1; colorizationColor: "black"; brightness: -1
            opacity: clock.glass ? 0.38 : 0.12
        }
        ShaderEffect {
            id: glassFx
            x: timeTxt.x - timeItem.mp; y: timeTxt.y - timeItem.mp
            width: maskFx.width; height: maskFx.height
            fragmentShader: Qt.resolvedUrl("glasstext.frag.qsb")
            readonly property point fp: { clock.px; clock.y; clock.x; timeItem.x; timeItem.y; timeTxt.x; timeTxt.width; return glassFx.mapToItem(clock.frame, 0, 0); }
            property variant src: clock.glassTex
            property variant mask: mask
            property variant hmap: hmap
            property vector2d itemSize: Qt.vector2d(width, height)
            property vector2d srcSize: Qt.vector2d(clock.frame.width, clock.frame.height)
            property vector2d srcOffset: Qt.vector2d(fp.x, fp.y)
            property real mode: clock.glass ? 1 : 0
            property real intensity: clock.glass ? clock.intensity : 0.55 + 0.4 * clock.intensity
            property real refract_: 22 * clock.u            // the panels shift by 42 px, their rim is three times as wide
            property real bevel: Math.max(5, clock.px * 0.0009 * Math.min(700, clock.weight) * 0.15)
            property color tint: clock.tint
            property vector2d lightDir: Qt.vector2d(clock.light.x, clock.light.y)
        }
        Text {     // no shader (software rendering, build mismatch): plain digits, the time is always readable
            visible: glassFx.status === ShaderEffect.Error || GraphicsInfo.api === GraphicsInfo.Software
            anchors.fill: timeTxt
            text: timeTxt.text; font: timeTxt.font
            horizontalAlignment: Text.AlignHCenter
            color: Qt.rgba(1, 1, 1, 0.88)
        }
    }
}
