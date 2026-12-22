// DesktopIcon — one file / folder / app on the desktop. Purely visual: all mouse handling lives in Desktop.qml.
//
// Selected look: a frosted, translucent grey rounded square behind the icon with a light rim (no accent colour).
import QtQuick
import QtQuick.Effects

Item {
    id: ic

    property var item: null              // { name, path, isDir, isApp, kind }
    property string source: ""           // resolved icon image
    property string fam: "Open Runde"
    property int iconSize: 48
    property bool selected: false
    property bool dropTarget: false      // another icon is being dragged over this one
    property bool dragging: false
    property string emoji: ""            // emoji shown on a folder ("" = none)
    property string label: ""            // the name shown under it (an app shortcut's Name=, not its file name)
    property color accent: "#0A84FF"
    property bool roundIcon: false       // a plain square picture (games' Icon= files): rounded like a macOS app icon

    readonly property int pad: 10
    readonly property int boxSize: iconSize + 2 * pad
    // pictures (screenshots) are shown as a short landscape thumbnail instead of a square one
    readonly property bool isPicture: item !== null && item.kind === "Image"
    readonly property int iconH: isPicture ? Math.round(iconSize * 0.6) : iconSize
    readonly property int boxH: iconH + 2 * pad

    opacity: dragging ? 0.82 : 1.0

    // ── selection / drop highlight ──
    Item {
        id: box
        anchors.horizontalCenter: parent.horizontalCenter
        y: 0
        width: ic.boxSize; height: ic.boxH
        opacity: (ic.selected || ic.dropTarget) ? 1 : 0

        // soft dark hairline just outside the rim, so the highlight stays readable on bright wallpapers
        Rectangle {
            anchors.fill: parent; anchors.margins: -1
            radius: 19
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(0, 0, 0, 0.16)
        }
        // frosted grey body
        Rectangle {
            anchors.fill: parent
            radius: 18
            color: ic.selected ? Qt.rgba(0.80, 0.82, 0.82, 0.32) : Qt.rgba(0.80, 0.82, 0.82, 0.22)
            border.width: 1.5
            border.color: Qt.rgba(1, 1, 1, ic.selected ? 0.42 : 0.30)
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.07) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.00) }
            }
        }
    }

    // ── the icon itself: app icon, folder, image thumbnail or a plain document ──
    // plain square pictures: drawn a bit smaller (themed icons have that margin built in) inside a squircle,
    // as macOS 26 does with icons that are not app-icon shaped
    Item {
        id: roundMask
        visible: false
        layer.enabled: ic.roundIcon
        width: img.width; height: img.height
        Rectangle { anchors.fill: parent; radius: width * 0.225; color: "white" }
    }
    Image {
        id: img
        readonly property real inset: ic.roundIcon ? Math.round(ic.iconSize * 0.09) : 0
        anchors.horizontalCenter: parent.horizontalCenter
        y: ic.pad + inset
        width: ic.iconSize - 2 * inset; height: ic.iconH - 2 * inset
        layer.enabled: ic.roundIcon
        layer.effect: MultiEffect { maskEnabled: true; maskSource: roundMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
        asynchronous: true; cache: true; smooth: true; mipmap: true
        fillMode: ic.item && ic.item.kind === "Image" ? Image.PreserveAspectCrop : Image.PreserveAspectFit
        sourceSize: Qt.size(ic.iconSize * 2, ic.iconSize * 2)
        source: ic.source
    }

    // ── emoji set on a folder: drawn on the folder's body ──
    Text {
        visible: ic.emoji !== ""
        anchors.horizontalCenter: img.horizontalCenter
        y: ic.pad + Math.round(ic.iconH * 0.34)
        text: ic.emoji
        font.pixelSize: Math.round(ic.iconSize * 0.42)
        renderType: Text.QtRendering
    }

    // ── name: as Finder: 12 px, white with a soft shadow; selected = white on a blue rounded label ──
    Rectangle {
        visible: ic.selected
        anchors.horizontalCenter: name.horizontalCenter
        y: name.y - 1
        width: Math.min(ic.width - 4, name.paintedWidth + 10)
        height: name.paintedHeight + 2
        radius: 5
        color: ic.accent
    }
    Text {
        id: name
        anchors.horizontalCenter: parent.horizontalCenter
        y: ic.boxH + 3
        width: parent.width - 10
        horizontalAlignment: Text.AlignHCenter
        maximumLineCount: 2; wrapMode: Text.Wrap; elide: Text.ElideMiddle
        text: ic.label !== "" ? ic.label : (ic.item ? (ic.item.isApp ? ic.item.name.replace(/\.desktop$/i, "") : ic.item.name) : "")
        color: "white"; font.family: ic.fam; font.pixelSize: 12; font.weight: Font.Medium
        layer.enabled: !ic.selected
        layer.effect: MultiEffect {
            shadowEnabled: true; shadowColor: Qt.rgba(0, 0, 0, 0.85)
            shadowBlur: 0.35; shadowVerticalOffset: 1; shadowHorizontalOffset: 0
        }
    }
}
