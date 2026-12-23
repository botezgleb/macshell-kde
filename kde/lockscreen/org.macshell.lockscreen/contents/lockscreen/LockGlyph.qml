// Copy of BarGlyph.qml for the lock screen: the menu bar's status icons, drawn from macOS' own proportions (measured on a 2x screen recording): one line weight for
// all of them, Wi-Fi with even bars, Control Center with full-size knobs. Drawn at twice the size and scaled down; keep width and
// height whole and even so the picture falls on whole pixels.
import QtQuick

Item {
    id: gl
    property string kind: ""
    property color color: "white"
    property real level: 3          // speaker 0..3, wifi 0..3
    property bool flag: false       // wifi off: a slash
    readonly property real lw: 1.3  // the common line weight
    width: 18; height: 18
    onKindChanged: cv.requestPaint()
    onColorChanged: cv.requestPaint()
    onLevelChanged: cv.requestPaint()
    onFlagChanged: cv.requestPaint()
    Canvas {
        id: cv
        width: gl.width * 2; height: gl.height * 2
        scale: 0.5; transformOrigin: Item.TopLeft
        smooth: true
        onPaint: {
            var c = getContext("2d"), PI = Math.PI;
            c.reset();
            c.scale(width / 18, height / 18);          // an 18 x 18 grid, 1 unit = 1 px at the normal size
            c.strokeStyle = gl.color; c.fillStyle = gl.color;
            c.lineWidth = gl.lw; c.lineCap = "round"; c.lineJoin = "round";
            function pill(x, y, w, h) {
                var r = h / 2;
                c.moveTo(x + r, y); c.lineTo(x + w - r, y); c.arc(x + w - r, y + r, r, -PI / 2, PI / 2, false);
                c.lineTo(x + r, y + h); c.arc(x + r, y + r, r, PI / 2, 1.5 * PI, false); c.closePath();
            }
            if (gl.kind === "cc") {
                c.lineWidth = 1.2;
                c.beginPath(); pill(2.6, 2.6, 12.8, 4.8); c.stroke();
                c.beginPath(); pill(4, 3.8, 5.4, 2.4); c.fill();
                c.beginPath(); pill(2, 10, 14, 6); c.fill();
                c.globalCompositeOperation = "destination-out";
                c.beginPath(); pill(8.8, 11.5, 5.4, 3); c.fill();
                c.globalCompositeOperation = "source-over";
            } else if (gl.kind === "wifi") {
                var cx = 9, cy = 15, h = PI * 0.262, bars = [[0, 3.3], [5.1, 7.2], [9.1, 11.2]];
                for (var i = 0; i < 3; i++) {
                    var on = gl.level > i;
                    c.globalAlpha = on ? 1 : 0.35;
                    var a = bars[i][0], b = bars[i][1];
                    c.beginPath();
                    if (a === 0) { c.moveTo(cx, cy); c.arc(cx, cy, b, -PI / 2 - h, -PI / 2 + h, false); }
                    else { c.arc(cx, cy, b, -PI / 2 - h, -PI / 2 + h, false); c.arc(cx, cy, a, -PI / 2 + h, -PI / 2 - h, true); }
                    c.closePath(); c.fill();
                }
                c.globalAlpha = 1;
                if (gl.flag) {
                    c.globalCompositeOperation = "destination-out"; c.lineWidth = 3.4;
                    c.beginPath(); c.moveTo(3, 3); c.lineTo(15, 15.6); c.stroke();
                    c.globalCompositeOperation = "source-over"; c.lineWidth = gl.lw;
                    c.beginPath(); c.moveTo(3, 3); c.lineTo(15, 15.6); c.stroke();
                }
            } else if (gl.kind === "search") {
                c.lineWidth = 1.45;
                c.beginPath(); c.arc(7.9, 7.9, 4.75, 0, 2 * PI); c.stroke();
                c.lineWidth = 1.7;
                c.beginPath(); c.moveTo(11.5, 11.5); c.lineTo(14.9, 14.9); c.stroke();
            } else if (gl.kind === "bluetooth") {
                c.beginPath();
                c.moveTo(5, 5.7); c.lineTo(12.4, 12.3); c.lineTo(9, 15.5); c.lineTo(9, 2.5); c.lineTo(12.4, 5.7); c.lineTo(5, 12.3);
                c.stroke();
            } else if (gl.kind === "bolt") {          // the battery's, measured on a Mac
                c.beginPath(); c.moveTo(11.1, 2.4); c.lineTo(4.8, 9.7); c.lineTo(8.7, 9.7); c.lineTo(7.1, 15.6); c.lineTo(13.4, 8.2); c.lineTo(9.6, 8.2); c.closePath(); c.fill(); c.lineWidth = 0.9; c.stroke();
            } else if (gl.kind === "bell") {
                c.beginPath();
                c.moveTo(3.2, 13.1);
                c.bezierCurveTo(4.6, 11.7, 4.8, 10.6, 4.8, 7.7);
                c.bezierCurveTo(4.8, 4.9, 6.6, 3, 9, 3);
                c.bezierCurveTo(11.4, 3, 13.2, 4.9, 13.2, 7.7);
                c.bezierCurveTo(13.2, 10.6, 13.4, 11.7, 14.8, 13.1);
                c.closePath(); c.stroke();
                c.beginPath(); c.arc(9, 14.3, 1.9, 0.12 * PI, 0.88 * PI, false); c.fill();
                c.beginPath(); c.moveTo(9, 2.2); c.lineTo(9, 3); c.stroke();
            } else if (gl.kind === "speaker") {
                c.beginPath();
                c.moveTo(1.9, 7.2); c.lineTo(4, 7.2); c.lineTo(7.2, 4.4); c.lineTo(7.2, 13.6); c.lineTo(4, 10.8); c.lineTo(1.9, 10.8);
                c.closePath(); c.fill(); c.lineWidth = 1.4; c.stroke();
                if (gl.level <= 0) {
                    c.lineWidth = gl.lw;
                    c.beginPath(); c.moveTo(10.8, 7); c.lineTo(14.8, 11); c.moveTo(14.8, 7); c.lineTo(10.8, 11); c.stroke();
                } else {
                    c.lineWidth = 1.4;
                    var n = gl.level > 2 ? 3 : (gl.level > 1 ? 2 : 1), R = [3.2, 5.8, 8.4];
                    for (var k = 0; k < 3; k++) {
                        c.globalAlpha = k < n ? 1 : 0.35;
                        c.beginPath(); c.arc(7.4, 9, R[k], -0.66 - k * 0.04, 0.66 + k * 0.04, false); c.stroke();
                    }
                    c.globalAlpha = 1;
                }
            }
        }
    }
}
