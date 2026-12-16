import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import "." as Modules

Rectangle {
    id: root

    radius: 4
    property int padding: 4
    color: Theme.backgroundColor

    implicitWidth: layout.implicitWidth + padding * 2
    implicitHeight: layout.implicitHeight + padding * 2

    readonly property bool menuOpen: trayMenu.opened
    readonly property var menuWindow: trayMenu

    function closeMenu() {
        trayMenu.close()
    }

    Modules.TrayMenu {
        id: trayMenu
    }

    RowLayout {
        id: layout
        anchors.centerIn: parent
        spacing: 6

        Repeater {
            model: SystemTray.items

            delegate: Item {
                id: trayIcon
                required property SystemTrayItem modelData

                implicitWidth: 20
                implicitHeight: 20

                Image {
                    anchors.fill: parent
                    anchors.margins: 2
                    source: trayIcon.modelData.icon
                    sourceSize: Qt.size(16, 16)
                }

                MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

                onClicked: (mouse) => {
                    if (mouse.button === Qt.LeftButton) {
                        if (trayIcon.modelData.onlyMenu) {
                            trayMenu.anchorItem = trayIcon
                            trayMenu.menu = trayIcon.modelData.menu
                            trayMenu.open()
                        } else {
                            trayIcon.modelData.activate()
                        }
                    } else if (mouse.button === Qt.RightButton) {
                        trayMenu.anchorItem = trayIcon
                        trayMenu.menu = trayIcon.modelData.menu
                        // trayMenu.visible = true
                        trayMenu.open()
                    } else if (mouse.button === Qt.MiddleButton) {
                        trayIcon.modelData.secondaryActivate()
                    }
                }
            }
            }
        }
    }
}

