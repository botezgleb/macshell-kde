/*
    SPDX-FileCopyrightText: 2014 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
    SPDX-FileCopyrightText: 2026 Kristen McWilliam <kristen@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQml
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects

import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.private.accessibility
import org.kde.plasma.workspace.keyboardlayout as Keyboards
import org.kde.plasma.private.keyboardindicator as KeyboardIndicator
import org.kde.kirigami as Kirigami
import org.kde.kscreenlocker as ScreenLocker
import org.kde.ki18n

import org.kde.plasma.private.sessions
import org.kde.breeze.components

Item {
    id: lockScreenUi

    // If we're using software rendering, draw outlines instead of shadows
    // See https://bugs.kde.org/show_bug.cgi?id=398317
    readonly property bool softwareRendering: GraphicsInfo.api === GraphicsInfo.Software
    // Whether we expect a given authenticator to prompt for a credential at all.
    // This is a shortcut around the NoPasswordUnlock.qml screen when dealing with prompt-less authenticators.
    property bool expectingPrompt: false // this is set for real when an authenticator is selected
    // <!* Whether we are expected to visualize the prompt message for the authenticator *>
    property bool showPrompt: false // this is set for real when an authenticator is selected

    function handleMessage(msg) {
        if (!msg) {
            return;
        }
        if (!root.notification) {
            root.notification += msg;
        } else if (root.notification.includes(msg)) {
            root.notificationRepeated();
        } else {
            root.notification += "\n" + msg
        }
        lockScreenRoot.uiVisible = true
    }

    property string pendingPassword

    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Complementary

    Connections {
        target: authenticator
        function onFailed(kind) {
            if (kind != 0) { // if this is coming from the noninteractive authenticators
                return;
            }
            const msg = i18ndc("plasma_shell_org.kde.plasma.desktop", "@info:status", "Unlocking failed");
            lockScreenUi.handleMessage(msg);
            root.clearPassword();
            authenticator.startAuthenticating();
            notificationRemoveTimer.restart();
            rejectPasswordAnimation.start();
        }

        function onSucceeded() {
            // This is important. It stops the all pending authentication processes, preventing timeouts etc.
            authenticator.stopAuthenticating()

            if (!lockScreenUi.expectingPrompt) {
                Qt.quit()
            }
            if (authenticator.hadPrompt) {
                Qt.quit();
            } else {
                mainStack.replace(null, Qt.resolvedUrl("NoPasswordUnlock.qml"),
                    {
                        userListModel: users
                    },
                    StackView.Immediate,
                );
                mainStack.forceActiveFocus();
            }
        }

        function onInfoMessageChanged() {
            lockScreenUi.handleMessage(authenticator.infoMessage);
        }

        function onErrorMessageChanged() {
            lockScreenUi.handleMessage(authenticator.errorMessage);
        }

        function onPromptChanged() {
            lockScreenUi.handleMessage(authenticator.prompt);
        }
        function onPromptForSecretChanged() {
            mainBlock.showPassword = false;
            mainBlock.mainPasswordBox.forceActiveFocus();
            if (lockScreenUi.showPrompt) {
                lockScreenUi.handleMessage(authenticator.promptForSecret);
            }
        }
    }

    SessionManagement {
        id: sessionManagement
    }

    AccessibilityStatus {
        id: accessibilityStatus
    }

    KeyboardIndicator.KeyState {
        id: capsLockState
        key: Qt.Key_CapsLock
    }

    Connections {
        target: sessionManagement
        function onAboutToSuspend() {
            root.clearPassword();
        }
    }

    RejectPasswordAnimation {
        id: rejectPasswordAnimation
        target: mainBlock.shakeItem
    }

    MouseArea {
        id: lockScreenRoot

        property bool uiVisible: false
        property bool seenPositionChange: false
        property bool blockUI: containsMouse && (mainStack.depth > 1 || mainBlock.helpOpen || mainBlock.mainPasswordBox.text.length > 0 || Keyboards.KWinVirtualKeyboard.visible)

        x: parent.x
        y: parent.y
        width: parent.width
        height: parent.height
        hoverEnabled: true
        cursorShape: uiVisible ? Qt.ArrowCursor : Qt.BlankCursor
        drag.filterChildren: true
        onPressed: { uiVisible = true; mainBlock.helpOpen = false; }
        onPositionChanged: {
            uiVisible = seenPositionChange;
            seenPositionChange = true;
        }
        onUiVisibleChanged: {
            if (uiVisible) {
                Window.window.requestActivate();
            }

            if (blockUI) {
                fadeoutTimer.running = false;
            } else if (uiVisible) {
                fadeoutTimer.restart();
            }
            if (uiVisible) {
                authenticator.startAuthenticating();
            } else {
                authenticator.stopAuthenticating();
            }
        }

        Timer { // heart beat keeping the backend active for as long as we are in visible state
            interval: 1000
            running: !authenticator.unlocked && parent.uiVisible
            repeat: true
            onTriggered: authenticator.startAuthenticating()
        }

        onBlockUIChanged: {
            if (blockUI) {
                fadeoutTimer.running = false;
                uiVisible = true;
            } else {
                fadeoutTimer.restart();
            }
        }
        ScreenLocker.ActiveScreenMonitor {
            id: activeScreenMonitor
            lockscreenState: ScreenLocker.LockscreenState
            window: lockScreenRoot.Window.window
            onActiveChanged: {
                if(!active) {
                    lockScreenRoot.uiVisible = false;
                }
            }
        }
        Keys.onEscapePressed: {
            // If the escape key is pressed, kscreenlocker will turn off the screen.
            // We do not want to show the password prompt in this case.
            if (uiVisible) {
                uiVisible = false;
                if (Keyboards.KWinVirtualKeyboard.visible) {
                    Keyboards.KWinVirtualKeyboard.active = false;
                }
                root.clearPassword();
            }
        }
        Keys.onPressed: event => {
            uiVisible = true;
            event.accepted = false;
        }
        Timer {
            id: fadeoutTimer
            interval: 10000
            onTriggered: {
                if (!lockScreenRoot.blockUI) {
                    mainBlock.mainPasswordBox.showPassword = false;
                    lockScreenRoot.uiVisible = false;
                }
            }
        }
        Timer {
            id: notificationRemoveTimer
            interval: 3000
            onTriggered: root.notification = ""
        }

        PropertyAnimation {
            id: launchAnimation
            target: lockScreenRoot
            property: "opacity"
            from: 0
            to: 1
            duration: Kirigami.Units.veryLongDuration * 2
        }

        Component.onCompleted: launchAnimation.start();

        // MacShell: as on macOS the wallpaper stays sharp and bright, with or without the password field
        // MacShell: MacLock's look (0-ss/MacShell) inside KDE's own greeter, which keeps doing the locking and the password.
        // "u" = one pixel of a 1080p-high screen, as in MacLock
        readonly property real u: height / 1080
        FontLoader { id: macFont; source: Qt.resolvedUrl("OpenRunde-Semibold.otf") }
        readonly property string fam: {
            for (const f of ["SF Pro Text", "SF Pro", "Inter"]) if (Qt.fontFamilies().indexOf(f) >= 0) return f;
            return macFont.status === FontLoader.Ready ? macFont.name : "sans-serif";
        }
        LockData { id: lockData }

        // the blurred album cover takes the wallpaper's place while the cover is big
        Item {
            id: artBack
            anchors.fill: parent
            visible: opacity > 0.002
            opacity: mediaLoader.item ? mediaLoader.item.artT : 0
            Image { id: artBackImg; anchors.fill: parent; visible: false; asynchronous: true; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(400, 400); source: mediaLoader.item ? mediaLoader.item.art : "" }
            MultiEffect { anchors.fill: parent; source: artBackImg; blurEnabled: true; blur: 1; blurMax: 64; blurMultiplier: 1.5; autoPaddingEnabled: false }
            Rectangle { anchors.fill: parent; color: "black"; opacity: lockScreenRoot.uiVisible ? 0.28 : 0.5; Behavior on opacity { NumberAnimation { duration: 1000 } } }
        }
        // what the glass refracts: the wallpaper (or that cover), half size and softly blurred
        Item {
            id: scene
            width: lockScreenRoot.width; height: lockScreenRoot.height
            visible: false
            ShaderEffectSource { anchors.fill: parent; sourceItem: wallpaper }
            MultiEffect { anchors.fill: parent; source: artBackImg; opacity: artBack.opacity; blurEnabled: true; blur: 1; blurMax: 64; blurMultiplier: 1.5; autoPaddingEnabled: false }
        }
        ShaderEffectSource { id: sceneTex; sourceItem: scene; visible: false; textureSize: Qt.size(Math.max(1, Math.round(lockScreenRoot.width / 2)), Math.max(1, Math.round(lockScreenRoot.height / 2))) }
        MultiEffect { id: sceneBlur; source: sceneTex; width: sceneTex.textureSize.width; height: sceneTex.textureSize.height; blurEnabled: true; blurMax: 32; blur: 0.35; autoPaddingEnabled: false; visible: false }
        ShaderEffectSource { id: glassTex; sourceItem: sceneBlur; mipmap: true; visible: false }

        LockClock {
            id: clock
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(98 * lockScreenRoot.u - 0.025 * squash * lockScreenRoot.height)
            frame: lockScreenRoot; glassTex: glassTex
            cfg: lockData.clockCfg; u: lockScreenRoot.u; fam: lockScreenRoot.fam
            squash: mediaLoader.item ? mediaLoader.item.artT : 0
            pointer: lockScreenRoot.uiVisible ? Qt.point(lockScreenRoot.mouseX, lockScreenRoot.mouseY) : Qt.point(-1, -1)
        }

        LockStatus {
            anchors.right: parent.right; anchors.rightMargin: 26 * lockScreenRoot.u
            y: 27 * lockScreenRoot.u - height / 2
            u: lockScreenRoot.u; fam: lockScreenRoot.fam
            onUsed: { lockScreenRoot.uiVisible = true; fadeoutTimer.restart(); }
        }
        LockNotifications {
            anchors { right: parent.right; rightMargin: 19 * lockScreenRoot.u }
            y: 57 * lockScreenRoot.u
            width: 400 * lockScreenRoot.u
            frame: lockScreenRoot; glassTex: glassTex; u: lockScreenRoot.u; fam: lockScreenRoot.fam
            notifs: lockData.notifs
            onActivated: { lockScreenRoot.uiVisible = true; mainBlock.mainPasswordBox.forceActiveFocus(); }
        }

        ListModel {
            id: users

            Component.onCompleted: {
                users.append({
                    name: kscreenlocker_userName,
                    realName: kscreenlocker_userName,
                    icon: kscreenlocker_userImage !== ""
                          ? "file://" + kscreenlocker_userImage.split("/").map(encodeURIComponent).join("/")
                          : "",
                })
            }
        }

        Connections {
            target: authenticator
            function onPamTimeoutChanged(): void {
                if (!authenticator.pamTimeout && lockScreenUi.pendingPassword.length > 0) {
                    authenticator.respond(lockScreenUi.pendingPassword);
                    lockScreenUi.pendingPassword = "";
                    mainBlock.enabled = true;
                }
            }
        }

        StackView {
            id: mainStack
            anchors {
                left: parent.left
                right: parent.right
            }
            height: lockScreenRoot.height
            focus: true //StackView is an implicit focus scope, so we need to give this focus so the item inside will have it

            initialItem: MainBlock {
                id: mainBlock
                lockScreenUiVisible: lockScreenRoot.uiVisible

                StackView.onStatusChanged: {
                    // prepare for presenting again to the user
                    if (StackView.status === StackView.Activating) {
                        mainPasswordBox.clear();
                        mainPasswordBox.focus = true;
                        root.notification = "";
                    }
                }
                userListModel: users

                authenticationTypeItem: RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.fillWidth: true
                    visible: authenticationTypeRepeater.count > 1

                    Repeater {
                        id: authenticationTypeRepeater
                        model: ScreenLocker.AuthenticatorModel

                        delegate: PlasmaComponents3.Button {
                            required property int type
                            required property string iconName
                            required property bool passwordField
                            required property bool expectingPrompt
                            required property string tooltip
                            required property bool showPrompt
                            required property bool functional

                            onFunctionalChanged: {
                                if (functional) {
                                    return
                                }
                                root.notification = ""
                                mainBlock.passwordInputVisible = false
                                lockScreenUi.handleMessage(KI18n.i18ndc(
                                    "plasma_shell_org.kde.plasma.desktop",
                                    "@info:status",
                                    "This authentication method is not functioning correctly. Please try another method, and check your system configuration."))
                            }

                            // Be careful if you remove this to ensure defunct handling is present in all scenarios (e.g. onClicked)
                            enabled: functional
                            icon.name: iconName
                            icon.color: functional ? undefined : Kirigami.Theme.negativeTextColor
                            checked: authenticator.authenticator === type
                            onClicked: {
                                authenticator.authenticator = type
                                root.notification = ""
                                mainBlock.passwordInputVisible = passwordField
                                lockScreenUi.expectingPrompt = expectingPrompt
                                lockScreenUi.showPrompt = showPrompt
                            }

                            PlasmaComponents3.ToolTip.text: tooltip
                            PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                            PlasmaComponents3.ToolTip.visible: hovered

                            Component.onCompleted: {
                                if (checked) {
                                    clicked()
                                }
                            }
                        }
                    }
                }

                notificationMessage: {
                    const parts = [];
                    if (capsLockState.locked) {
                        parts.push(i18ndc("plasma_shell_org.kde.plasma.desktop", "@info:status", "Caps Lock is on"));
                    }
                    if (accessibilityStatus.slowKeysEnabled) {
                        parts.push(i18ndc("plasma_shell_org.kde.plasma.desktop", "@info:status", "Slow Keys are enabled"));
                    }
                    if (root.notification) {
                        parts.push(root.notification);
                    }
                    return parts.join(" • ");
                }

                onPasswordResult: password => {
                    if (authenticator.pamTimeout) {
                        lockScreenUi.pendingPassword = password
                        mainBlock.enabled = false
                    } else {
                        authenticator.respond(password)
                    }
                }

                u: lockScreenRoot.u; fam: lockScreenRoot.fam
                frame: lockScreenRoot; glassTex: glassTex
                hasFingerprint: lockData.fingerprint
                lift: Keyboards.KWinVirtualKeyboard.visible ? lockScreenRoot.height * 0.42 : 0
                onWake: { lockScreenRoot.uiVisible = true; fadeoutTimer.restart(); }
                helpItems: {
                    const l = [{ text: Keyboards.KWinVirtualKeyboard.visible ? "Hide On-Screen Keyboard" : "On-Screen Keyboard", run: () => lockScreenRoot.toggleKeyboard() }];
                    if (sessionManagement.canSwitchUser) l.push({ text: "Switch User\u2026", run: () => sessionManagement.switchUser() });
                    if (sessionManagement.canSuspend) l.push({ text: "Sleep", run: () => sessionManagement.suspend() });
                    if (sessionManagement.canHibernate) l.push({ text: "Hibernate", run: () => sessionManagement.hibernate() });
                    return l;
                }
            }
        }
        function toggleKeyboard() {
            if (Keyboards.KWinVirtualKeyboard.visible) {
                Keyboards.KWinVirtualKeyboard.active = false;
            } else {
                // Otherwise the password field loses focus and on-screen keyboard keystrokes get eaten
                mainBlock.mainPasswordBox.forceActiveFocus();
                Keyboards.KWinVirtualKeyboard.forceActivate();
            }
        }

        Loader {
            id: mediaLoader
            z: 1
            active: config.showMediaControls
            source: "MediaControls.qml"
            anchors.horizontalCenter: parent.horizontalCenter
            y: clock.y + clock.height + 16 * lockScreenRoot.u
            onLoaded: {
                item.frame = lockScreenRoot; item.glassTex = glassTex;
                item.u = Qt.binding(() => lockScreenRoot.u); item.fam = Qt.binding(() => lockScreenRoot.fam);
            }
            Connections { target: mediaLoader.item; function onUsed() { lockScreenRoot.uiVisible = true; fadeoutTimer.restart(); } }
        }

        Loader {
            z: 2
            active: root.viewVisible
            source: "LockOsd.qml"
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
                bottomMargin: Kirigami.Units.gridUnit
            }
        }
    }
}
