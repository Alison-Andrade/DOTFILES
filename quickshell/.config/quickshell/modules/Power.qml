import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland as Wayland
import "." as Modules

FocusScope {
    id: root

    clip: true
    implicitWidth: confirmationOpen
        ? Math.max(layout.implicitWidth + 8, confirmationTitle.implicitWidth + 16,
                   confirmationButtons.implicitWidth + 16)
        : layout.implicitWidth + 8
    implicitHeight: confirmationOpen ? 128 : 28

    property bool confirmationOpen: false
    property bool confirmingReboot: false

    Behavior on implicitWidth {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }
    Behavior on implicitHeight {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    Keys.onEscapePressed: root.closeConfirmation()

    property PanelWindow barWindow

    property bool expanded: false
    readonly property bool hovering: poweroff.hovered
                                || idleInhibit.hovered
                                || nightLight.hovered
                                || logout.hovered
                                || reboot.hovered
                                || lock.hovered
                                || suspend.hovered
                                || root.confirmationOpen

    onHoveringChanged: {
        if (hovering) {
            colapseTimer.stop()
            root.expanded = true
        } else {
            colapseTimer.start()
        }
    }

    Timer {
        id: colapseTimer
        interval: 200
        onTriggered: root.expanded = false
    }

    function openConfirmation(restart) {
        colapseTimer.stop()
        root.expanded = true
        root.confirmingReboot = restart
        root.confirmationOpen = true
        Qt.callLater(() => {
            if (root.confirmationOpen) root.forceActiveFocus()
        })
    }

    function closeConfirmation() {
        root.confirmationOpen = false
        root.focus = false
        if (!root.hovering) colapseTimer.restart()
    }

    function confirmAction() {
        if (!root.confirmationOpen) return
        const command = root.confirmingReboot ? "reboot" : "poweroff"
        root.closeConfirmation()
        Quickshell.execDetached(["systemctl", command])
    }

    Item {
        id: confirmationPanel
        x: 4
        y: 35
        width: parent.width - 8
        height: 93
        opacity: root.confirmationOpen ? 1 : 0
        visible: opacity > 0
        enabled: root.confirmationOpen

        Behavior on opacity { NumberAnimation { duration: 120 } }

        Rectangle {
            width: parent.width
            height: 1
            color: "#333338"
        }

        Text {
            id: confirmationTitle
            x: 4
            y: 13
            text: root.confirmingReboot ? "Reiniciar o sistema?" : "Desligar o sistema?"
            color: Theme.foregroundColor
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
        }

        Row {
            id: confirmationButtons
            anchors.right: parent.right
            anchors.rightMargin: 4
            y: 47
            spacing: 8

            Rectangle {
                width: cancelText.implicitWidth + 20
                height: 30
                radius: 4
                color: cancelArea.containsMouse ? Theme.hoverColor : "transparent"
                border.color: Theme.hoverColor
                border.width: 1

                Accessible.role: Accessible.Button
                Accessible.name: "Cancelar"
                Accessible.onPressAction: root.closeConfirmation()

                Text {
                    id: cancelText
                    anchors.centerIn: parent
                    text: "Cancelar"
                    color: Theme.foregroundColor
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                }

                MouseArea {
                    id: cancelArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.closeConfirmation()
                }
            }

            Rectangle {
                width: confirmText.implicitWidth + 20
                height: 30
                radius: 4
                color: confirmArea.containsMouse ? Qt.lighter(Theme.dangerColor, 1.1) : Theme.dangerColor

                Accessible.role: Accessible.Button
                Accessible.name: root.confirmingReboot ? "Reiniciar" : "Desligar"
                Accessible.onPressAction: root.confirmAction()

                Text {
                    id: confirmText
                    anchors.centerIn: parent
                    text: root.confirmingReboot ? "  Reiniciar" : "⏻  Desligar"
                    color: Theme.backgroundColor
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                }

                MouseArea {
                    id: confirmArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.confirmAction()
                }
            }
        }
    }

    RowLayout {
        id: layout
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.rightMargin: 4
        spacing: 4

        // Manter o sistema ativo. Não tem efeito visível, então fica à mostra ao lado
        // do botão de desligar enquanto estiver ligado, para não ser esquecido.
        Modules.IconButton {
            id: idleInhibit
            readonly property bool active: IdleInhibitService.active
            icon: active ? "\uf06e" : "\uf070"
            name: "Manter sistema ativo: " + (active ? "ativado" : "desativado")
            shown: root.expanded || active
            iconColor: active ? Theme.accentColor : Theme.foregroundColor
            onClicked: IdleInhibitService.toggle()

            Wayland.IdleInhibitor {
                window: root.barWindow
                enabled: idleInhibit.active
            }
        }

        Modules.NightLight {
            id: nightLight
            implicitWidth: root.expanded ? 28 : 0
            clip: true
            visible: implicitWidth > 0

            Behavior on implicitWidth {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }
        }

        Modules.IconButton {
            id: suspend
            icon: "󰤄"
            name: "Suspender"
            shown: root.expanded
            onClicked: Quickshell.execDetached(["systemctl", "suspend"])
        }

        Modules.IconButton {
            id: lock
            icon: "󰌾"
            name: "Bloquear"
            shown: root.expanded
            // Passa pelo hypridle (lock_cmd), que evita abrir um segundo hyprlock.
            onClicked: Quickshell.execDetached(["loginctl", "lock-session"])
        }

        Modules.IconButton {
            id: logout
            icon: "󰍃"
            name: "Sair da sessão"
            shown: root.expanded
            // A sessão roda sob o uwsm, que encerra os serviços dela em ordem.
            onClicked: Quickshell.execDetached(["uwsm", "stop"])
        }

        Modules.IconButton {
            id: reboot
            icon: ""
            name: "Reiniciar"
            shown: root.expanded
            highlighted: root.confirmationOpen && root.confirmingReboot
            iconColor: highlighted ? Theme.dangerColor : Theme.foregroundColor
            onClicked: root.openConfirmation(true)
        }

        Modules.IconButton {
            id: poweroff
            icon: "⏻"
            name: "Desligar"
            highlighted: root.confirmationOpen && !root.confirmingReboot
            iconColor: highlighted ? Theme.dangerColor : Theme.foregroundColor
            onClicked: root.openConfirmation(false)
        }
    }
}
