import QtQuick
import Quickshell
import Quickshell.Wayland as Wayland

Rectangle {
    id: root

    required property PanelWindow barWindow
    readonly property bool active: IdleInhibitService.active

    anchors.centerIn: parent
    implicitWidth: 28
    implicitHeight: 28
    radius: 4
    color: mouseArea.containsMouse ? Theme.hoverColor : "transparent"

    Accessible.role: Accessible.Button
    Accessible.name: "Manter sistema ativo: " + (root.active ? "ativado" : "desativado")
    Accessible.checkable: true
    Accessible.checked: root.active
    Accessible.onPressAction: IdleInhibitService.toggle()

    Wayland.IdleInhibitor {
        window: root.barWindow
        enabled: root.active
    }

    Behavior on color { ColorAnimation { duration: 150 } }

    Text {
        anchors.centerIn: parent
        text: root.active ? "" : ""
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        color: root.active ? Theme.accentColor : Theme.foregroundColor
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: IdleInhibitService.toggle()
    }
}
