// KDE port: is the Super (Meta) key held right now? KWin tells through its keystate protocol, no keyboard focus needed.
// (a file of its own: the module comes with plasma-workspace, a Loader copes with its absence)
import QtQuick
import org.kde.plasma.private.keyboardindicator as KI

Item {
    readonly property bool held: ks.pressed
    KI.KeyState { id: ks; key: Qt.Key_Meta }
}
