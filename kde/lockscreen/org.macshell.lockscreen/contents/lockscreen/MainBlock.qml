/*
    SPDX-FileCopyrightText: 2016 David Edmundson <davidedmundson@kde.org>

    SPDX-License-Identifier: LGPL-2.0-or-later
*/
// MacShell: macOS' own layout instead of Breeze's: a small round picture, the password pill with the arrow inside, a round
// "?" button and one line of text under them. The picture and the text always show; the pill comes with the first key or
// mouse movement. The password logic is Breeze's.

import QtQuick
import QtQuick.Effects

import org.kde.kirigami as Kirigami
import org.kde.kscreenlocker as ScreenLocker

FocusScope {
    id: sessionManager
    focus: true

    property real u: 1
    property string fam
    property Item frame
    property var glassTex
    property var userListModel
    property bool hasFingerprint: false
    property alias passwordInputVisible: passwordLayout.enabled
    readonly property alias mainPasswordBox: passwordBox
    readonly property alias shakeItem: panel
    property bool lockScreenUiVisible: false
    property alias showPassword: passwordBox.showPassword
    property alias authenticationTypeItem: authTypes.data
    property string notificationMessage
    property var helpItems: []          // [{ text, run }]: what the "?" button offers
    property bool helpOpen: false
    onLockScreenUiVisibleChanged: if (!lockScreenUiVisible) helpOpen = false
    property real lift: 0               // room for the on-screen keyboard

    signal passwordResult(string password)
    signal wake()                       // a key arrived while the pill was hidden

    function startLogin() {
        const password = passwordBox.text

        // This is partly because it looks nicer, but more importantly it
        // works round a Qt bug that can trigger if the app is closed with a
        // TextField focused.
        //
        // See https://bugreports.qt.io/browse/QTBUG-55460
        loginButton.forceActiveFocus();
        passwordBox.showPassword = false;
        passwordResult(password);
    }
    function playHighlightAnimation() { bounce.restart(); }

    Item {
        id: panel
        width: parent.width; height: parent.height
        y: -sessionManager.lift
        Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

        // the picture
        Item {
            id: face
            width: 2 * Math.round(28 * sessionManager.u); height: width
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(914 * sessionManager.u - height / 2)
            readonly property string src: sessionManager.userListModel && sessionManager.userListModel.count > 0 ? sessionManager.userListModel.get(0).icon : ""
            RectangularShadow { anchors.fill: parent; radius: width / 2; blur: 12 * sessionManager.u; color: Qt.rgba(0, 0, 0, 0.35) }
            Image { id: faceImg; anchors.fill: parent; source: face.src; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(face.width * 2, face.width * 2); visible: false }
            Rectangle { id: faceMask; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: true; layer.smooth: true }
            MultiEffect { anchors.fill: parent; visible: faceImg.status === Image.Ready; source: faceImg; maskEnabled: true; maskSource: faceMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
            Rectangle {
                anchors.fill: parent; radius: width / 2; visible: faceImg.status !== Image.Ready; color: "#8E8E93"
                Kirigami.Icon { anchors.centerIn: parent; width: parent.width * 0.6; height: width; source: "user-identity"; isMask: true; color: "white" }
            }
        }

        // the pill
        Item {
            id: passwordLayout
            readonly property bool shown: enabled && (sessionManager.lockScreenUiVisible || passwordBox.text.length > 0)
            width: 2 * Math.round(97 * sessionManager.u); height: 2 * Math.round(17 * sessionManager.u)
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(973 * sessionManager.u - height / 2)
            opacity: shown ? 1 : 0          // never `visible: false`: the hidden field must keep the focus to get the first key
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

            LockGlass { anchors.fill: parent; src: sessionManager.glassTex; frame: sessionManager.frame; cornerR: height / 2; thickness: 14; tint: 0; shadowAmt: 0.25 }
            Rectangle { anchors.fill: parent; radius: height / 2; color: Qt.rgba(0.88, 0.90, 0.94, 0.50) }
            MouseArea { anchors.fill: parent; enabled: passwordLayout.shown; cursorShape: Qt.IBeamCursor; onPressed: passwordBox.forceActiveFocus() }

            Text {
                x: passwordBox.x; anchors.verticalCenter: parent.verticalCenter
                visible: passwordBox.text === ""
                text: "Password"
                color: Qt.rgba(1, 1, 1, 0.80); font.family: sessionManager.fam; font.pixelSize: 13.5 * sessionManager.u; font.weight: Font.Medium
            }
            TextInput {
                id: passwordBox
                property bool showPassword: false
                x: 15 * sessionManager.u
                width: loginButton.x - x - 6 * sessionManager.u; height: parent.height
                verticalAlignment: TextInput.AlignVCenter
                clip: true
                focus: true
                text: PasswordSync.password
                echoMode: showPassword ? TextInput.Normal : TextInput.Password
                passwordCharacter: "●"
                passwordMaskDelay: 0
                inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText | Qt.ImhSensitiveData
                color: "white"; selectionColor: Qt.rgba(1, 1, 1, 0.35); selectedTextColor: "white"
                font.family: sessionManager.fam; font.pixelSize: 13 * sessionManager.u; font.letterSpacing: 1.5 * sessionManager.u
                selectByMouse: true
                // no blinking while the pill is hidden: it would redraw the screen for nothing
                cursorVisible: passwordLayout.shown && activeFocus
                Accessible.name: "Password"

                onAccepted: if (sessionManager.lockScreenUiVisible) sessionManager.startLogin()

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) { event.accepted = false; return; }
                    if (event.matches(StandardKey.Undo)) { event.accepted = true; return; }
                    if (event.key === Qt.Key_U && (event.modifiers & Qt.ControlModifier)) { clear(); event.accepted = true; return; }
                    const hidden = !sessionManager.lockScreenUiVisible;
                    sessionManager.wake();
                    // Return on the hidden pill only brings it up, it must not send an empty password
                    event.accepted = hidden && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter);
                }

                Connections {
                    target: root
                    function onClearPassword() {
                        passwordBox.forceActiveFocus()
                        passwordBox.text = "";
                        passwordBox.text = Qt.binding(() => PasswordSync.password);
                    }
                    function onNotificationRepeated() {
                        sessionManager.playHighlightAnimation();
                    }
                }
            }
            Binding {
                target: PasswordSync
                property: "password"
                value: passwordBox.text
            }

            Item {
                id: loginButton
                width: 2 * Math.round(12.5 * sessionManager.u); height: width
                anchors { right: parent.right; rightMargin: (parent.height - height) / 2; verticalCenter: parent.verticalCenter }
                opacity: passwordBox.text.length > 0 ? (arrowMa.pressed ? 0.6 : 1) : 0
                Behavior on opacity { NumberAnimation { duration: 140 } }
                Accessible.role: Accessible.Button
                Accessible.name: i18ndc("plasma_shell_org.kde.plasma.desktop", "@action:button accessible only", "Unlock")
                Accessible.onPressAction: sessionManager.startLogin()
                Canvas {
                    width: parent.width * 2; height: width; scale: 0.5; transformOrigin: Item.TopLeft
                    onPaint: {
                        const c = getContext("2d"); c.reset(); c.scale(width / 25, height / 25);
                        c.strokeStyle = "white"; c.lineWidth = 1.7; c.lineCap = "round"; c.lineJoin = "round";
                        c.beginPath(); c.arc(12.5, 12.5, 11.2, 0, 2 * Math.PI); c.stroke();
                        c.beginPath(); c.moveTo(7.3, 12.5); c.lineTo(17.4, 12.5); c.moveTo(13.3, 8.3); c.lineTo(17.5, 12.5); c.lineTo(13.3, 16.7); c.stroke();
                    }
                }
                MouseArea { id: arrowMa; anchors.fill: parent; anchors.margins: -3; enabled: passwordLayout.shown && passwordBox.text.length > 0; onClicked: sessionManager.startLogin() }
                Keys.onEnterPressed: sessionManager.startLogin()
                Keys.onReturnPressed: sessionManager.startLogin()
            }
        }

        // "?": on macOS the password hint; here also what Breeze keeps in its buttons
        Item {
            id: help
            width: 2 * Math.round(13.5 * sessionManager.u); height: width
            x: passwordLayout.x + passwordLayout.width + 10 * sessionManager.u
            anchors.verticalCenter: passwordLayout.verticalCenter
            opacity: sessionManager.lockScreenUiVisible ? (helpMa.pressed ? 0.6 : 1) : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Rectangle { anchors.fill: parent; radius: width / 2; color: Qt.rgba(0, 0, 0, 0.12); border.width: 2 * sessionManager.u; border.color: "white" }
            Text { anchors.centerIn: parent; text: "?"; color: "white"; font.family: sessionManager.fam; font.pixelSize: 17 * sessionManager.u; font.weight: Font.Bold }
            MouseArea { id: helpMa; anchors.fill: parent; anchors.margins: -4; onClicked: sessionManager.helpOpen = !sessionManager.helpOpen }
        }
        Item {
            id: menu
            width: 210 * sessionManager.u; height: menuCol.height + 12 * sessionManager.u
            x: help.x + help.width / 2 - 24 * sessionManager.u
            y: help.y - height - 10 * sessionManager.u
            opacity: sessionManager.helpOpen ? 1 : 0
            visible: opacity > 0
            scale: sessionManager.helpOpen ? 1 : 0.96; transformOrigin: Item.BottomLeft
            Behavior on opacity { NumberAnimation { duration: 130 } }
            Behavior on scale { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
            LockGlass { anchors.fill: parent; src: sessionManager.glassTex; frame: sessionManager.frame; cornerR: 16 * sessionManager.u; thickness: 20; tint: 0.5; shadowAmt: 0.5 }
            MouseArea { anchors.fill: parent }
            Column {
                id: menuCol
                x: 6 * sessionManager.u; y: 6 * sessionManager.u; width: parent.width - 2 * x
                Repeater {
                    model: sessionManager.helpItems
                    delegate: Item {
                        id: mi
                        required property var modelData
                        width: menuCol.width; height: 28 * sessionManager.u
                        Rectangle { anchors.fill: parent; radius: 10 * sessionManager.u; color: Qt.rgba(1, 1, 1, 0.16); visible: miMa.containsMouse }
                        Text { x: 10 * sessionManager.u; anchors.verticalCenter: parent.verticalCenter; text: mi.modelData.text; color: "white"; font.family: sessionManager.fam; font.pixelSize: 13.5 * sessionManager.u; font.weight: Font.Medium }
                        MouseArea { id: miMa; anchors.fill: parent; hoverEnabled: true; onClicked: { sessionManager.helpOpen = false; mi.modelData.run(); } }
                    }
                }
            }
        }

        // the line under the pill; what goes wrong is said here too
        Text {
            id: hint
            anchors.horizontalCenter: parent.horizontalCenter
            // right under the picture until the pill comes
            y: Math.round((passwordLayout.shown ? 1010 : 966) * sessionManager.u - height / 2)
            Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            width: Math.min(implicitWidth, parent.width * 0.8)
            horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
            textFormat: Text.PlainText
            property string failure: ""
            text: failure !== "" ? failure : (sessionManager.notificationMessage !== "" ? sessionManager.notificationMessage
                  : (sessionManager.hasFingerprint && (authenticator.authenticatorTypes & ScreenLocker.Authenticator.Fingerprint) ? "Touch ID or Enter Password"
                  : (authenticator.authenticatorTypes & ScreenLocker.Authenticator.Smartcard ? "Insert Smart Card or Enter Password" : "Enter Password")))
            color: "white"; font.family: sessionManager.fam; font.pixelSize: 14.3 * sessionManager.u; font.weight: Font.DemiBold
            layer.enabled: true
            layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.4; shadowOpacity: 0.45; shadowVerticalOffset: 1 }
            SequentialAnimation {
                id: bounce
                NumberAnimation { target: hint; property: "scale"; to: 1.08; duration: 110; easing.type: Easing.OutCubic }
                NumberAnimation { target: hint; property: "scale"; to: 1; duration: 220; easing.type: Easing.OutCubic }
            }
            Timer { id: failureOver; interval: 3000; onTriggered: hint.failure = "" }
            Connections {
                target: authenticator
                function onNoninteractiveError(kind, auth) {     // fingerprint or smartcard not recognised
                    if (kind === ScreenLocker.Authenticator.Fingerprint && !sessionManager.hasFingerprint) return;
                    hint.failure = auth.errorMessage;
                    if (hint.failure !== "") { failureOver.restart(); bounce.restart(); }
                }
            }
        }
        Item {      // only when there is a choice of ways to unlock
            id: authTypes
            anchors { horizontalCenter: parent.horizontalCenter; bottom: face.top; bottomMargin: 16 * sessionManager.u }
            width: childrenRect.width; height: childrenRect.height
            opacity: sessionManager.lockScreenUiVisible ? 1 : 0
        }
    }
}
