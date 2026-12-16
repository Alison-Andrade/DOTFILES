import QtQuick
import Quickshell.Io

Item {
    id: root

    anchors.centerIn: parent
    implicitWidth: icon.implicitWidth + 7
    implicitHeight: 28

    Accessible.role: Accessible.Button
    Accessible.name: "Abrir menu de aplicativos"
    Accessible.onPressAction: launcher.running = true

    Process {
        id: launcher
        command: ["rofi", "-show", "drun", "-show-icons", "-modi", "drun,run"]
    }

    Text {
        id: icon
        anchors.centerIn: parent
        text: "󰣇"
        font.family: Theme.fontFamily
        font.pixelSize: 18
        font.bold: true
        color: menuArea.containsMouse ? "#339cd0" : Theme.foregroundColor
    }

    MouseArea {
        id: menuArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: launcher.running = true
    }
}
