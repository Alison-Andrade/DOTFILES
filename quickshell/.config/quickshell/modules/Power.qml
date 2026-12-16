import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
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
    readonly property bool hovering: powerArea.containsMouse 
                                || nightLight.hovered
                                || logoutArea.containsMouse
                                || rebootArea.containsMouse
                                || lockArea.containsMouse
                                || suspendArea.containsMouse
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

    Process {
        id: sysCommand
    }

    function runCmd(cmd) {
        sysCommand.command = ["sh", "-c", cmd]
        sysCommand.running = true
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
        const command = root.confirmingReboot ? "systemctl reboot" : "poweroff"
        root.closeConfirmation()
        root.runCmd(command)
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

        Modules.NightLight {
            id: nightLight
            implicitWidth: root.expanded ? 28 : 0
            clip: true
            visible: implicitWidth > 0

            Behavior on implicitWidth {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }
        }

        Rectangle {
            id: suspend
            implicitHeight: 28
            implicitWidth: root.expanded ? 28 : 0
            clip: true
            visible: implicitWidth > 0

            color: suspendArea.containsMouse ? Theme.hoverColor : "transparent"
            radius: 4

            Behavior on implicitWidth {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            Behavior on color {
                ColorAnimation {
                    duration: 150
                }
            }


            Text {
                text: "󰤄"
                anchors.centerIn: parent
                font.pixelSize: Theme.fontSize
                font.family: Theme.fontFamily
                color: Theme.foregroundColor
            }

            MouseArea {
                id: suspendArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.runCmd("systemctl suspend")
            }
        }

        Rectangle {
            id: lock
            implicitHeight: 28
            implicitWidth: root.expanded ? 28 : 0
            clip: true
            visible: implicitWidth > 0

            color: lockArea.containsMouse ? Theme.hoverColor : "transparent"
            radius: 4

            Behavior on implicitWidth {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            Behavior on color {
                ColorAnimation {
                    duration: 150
                }
            }

            Text {
                text: "󰌾"
                anchors.centerIn: parent
                font.pixelSize: Theme.fontSize
                font.family: Theme.fontFamily
                color: Theme.foregroundColor
            }

            MouseArea {
                id: lockArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor


                onClicked: root.runCmd("hyprlock")
            }
        }

        Rectangle {
            id: logout
            implicitHeight: 28
            implicitWidth: root.expanded ? 28 : 0
            clip: true
            visible: implicitWidth > 0

            color: logoutArea.containsMouse ? Theme.hoverColor : "transparent"
            radius: 4

            Behavior on implicitWidth {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            Behavior on color {
                ColorAnimation {
                    duration: 150
                }
            }

            Text {
                text: "󰍃"
                anchors.centerIn: parent
                font.pixelSize: Theme.fontSize
                font.family: Theme.fontFamily
                color: Theme.foregroundColor
            }

            MouseArea {
                id: logoutArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                onClicked: root.runCmd("loginctl kill-session $XDG_SESSION_ID")
            }
        }

        Rectangle {
            id: reboot
            implicitHeight: 28
            implicitWidth: root.expanded ? 28 : 0
            clip: true
            visible: implicitWidth > 0

            color: rebootArea.containsMouse || (root.confirmationOpen && root.confirmingReboot)
                ? Theme.hoverColor : "transparent"
            radius: 4

            Accessible.role: Accessible.Button
            Accessible.name: "Reiniciar"
            Accessible.onPressAction: root.openConfirmation(true)

            Behavior on implicitWidth {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            Behavior on color {
                ColorAnimation { duration: 150 }
            }

            Text {
                text: ""
                anchors.centerIn: parent
                font.pixelSize: Theme.fontSize
                font.family: Theme.fontFamily
                color: root.confirmationOpen && root.confirmingReboot ? Theme.dangerColor : Theme.foregroundColor
            }

            MouseArea {
                id: rebootArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openConfirmation(true)
            }
        }

        Rectangle {
            id: poweroff
            implicitHeight: 28
            implicitWidth: 28

            color: powerArea.containsMouse || (root.confirmationOpen && !root.confirmingReboot)
                ? Theme.hoverColor : "transparent"
            radius: 4

            Behavior on color {
                ColorAnimation {
                    duration: 150
                }
            }

            Text {
                text: "⏻"
                anchors.centerIn: parent
                font.pixelSize: Theme.fontSize
                font.family: Theme.fontFamily
                color: root.confirmationOpen && !root.confirmingReboot ? Theme.dangerColor : Theme.foregroundColor
            }

            MouseArea {
                id: powerArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                onClicked: root.openConfirmation(false)
            }
        }
    }
}
