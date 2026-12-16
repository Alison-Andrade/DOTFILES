import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import "."

Item {

    id: root

    anchors.centerIn: parent

    // implicitHeight: layout.implicitHeight
    implicitWidth: layout.implicitWidth

    property HyprlandMonitor monitor

    RowLayout {
        id: layout
        spacing: 1

        anchors.centerIn: parent

        function getWorkspaces() {
            if (!root.monitor) return []

            return Hyprland.workspaces.values
                .filter(ws => ws.monitor === root.monitor && ws.id >= 0)
                .sort((a, b) => a.id - b.id)
        }

        property var workspaceList: getWorkspaces()

        Repeater {
            model: layout.workspaceList

            delegate: Rectangle {
                id: wsButton

                required property var modelData

                readonly property bool isFocused: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id === modelData.id : false

                implicitWidth: 36
                implicitHeight: 24
                radius: 4

                color: hoverArea.containsMouse 
                    ? Theme.hoverColor 
                    : (isFocused ? Theme.hoverColor : "transparent")

                border.color: isFocused ? Theme.foregroundColor : "transparent"
                border.width: isFocused ? 1 : 0

                Behavior on color {
                    ColorAnimation { duration: 150 }
                }

                Behavior on border.color {
                    ColorAnimation { duration: 150 }
                }

                Text {
                    anchors.centerIn: parent
                    text: wsButton.modelData.id.toString()
                    color: Theme.foregroundColor
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    font.bold: true
                }

                MouseArea {
                    id: hoverArea
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wsButton.modelData.activate()
                    
                    hoverEnabled: true
                }
            }
        }
    }
}