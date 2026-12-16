import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "." as Modules

PanelWindow {
    id: window

    readonly property HyprlandMonitor hyprMonitor: Hyprland.monitorFor(window.screen)

    required property var modelData
    screen: modelData

    anchors {
        top: true
        left: true
        right: true
    }

    // Mantém a superfície Wayland estável; só os módulos e a máscara se expandem.
    implicitHeight: modelData ? modelData.height : 32
    color: "transparent"

    WlrLayershell.exclusiveZone: 32
    WlrLayershell.keyboardFocus: wifi.expanded || volume.expanded || power.confirmationOpen
        || (clock.expanded && clock.pinned)
        ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    mask: Region {
        item: barInteractiveArea
        Region { item: clockBox }
        Region { item: wifiBox.visible ? wifiBox : null }
        Region { item: volumeBox }
        Region { item: powerBox }
    }

    Item {
        id: barInteractiveArea
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 32
    }

    Modules.MenuDismissArea {
        anchors.fill: parent
        z: 1000
        windows: [window, tray.menuWindow]
        menus: [
            { item: clockBox, open: clock.expanded, close: () => {
                clock.pinned = false
                clock.expanded = false
            } },
            { item: wifiBox, open: wifi.expanded, close: () => wifi.expanded = false },
            { item: batteryBox, open: battery.expanded, close: () => battery.expanded = false },
            { item: volumeBox, open: volume.expanded, close: () => volume.expanded = false },
            { item: trayBox, open: tray.menuOpen, close: () => tray.closeMenu() },
            { item: powerBox, open: power.expanded || power.confirmationOpen, close: () => {
                power.closeConfirmation()
                power.expanded = false
            } }
        ]
    }

    GlobalShortcut {
        name: "toggleWallpaperSelector"
        onPressed: {
            if (Hyprland.focusedMonitor === window.hyprMonitor) {
                clock.selectMode("wallpaper")
            }
        }
    }

    Rectangle {
        id: topBorderStrip
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 4
        color: Theme.backgroundColor
        z: 99 // Garante que fique acima/alinhado perfeitamente com os módulos
    }

    RowLayout {

        // Widgets na esquerda

        anchors.left: parent.left
        anchors.top: topBorderStrip.bottom
        anchors.leftMargin: 0
        spacing: 0

        // Modules.ModuleBox {
        //     Modules.Menu {}
        // }

        Modules.ModuleBox {
            Modules.Workspaces {
                monitor: window.hyprMonitor
            }
        }
    }

    RowLayout {

        // Widgets centro

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: topBorderStrip.bottom
        spacing: 8

        Modules.ModuleBox {
            id: clockBox

            contentH: clock.implicitHeight
            Layout.preferredHeight: contentH

            Modules.ClockCalendar {
                id: clock
                anchors.centerIn: parent
                onExpandedChanged: {
                    if (expanded) {
                        wifi.expanded = false
                        volume.expanded = false
                        power.closeConfirmation()
                    }
                }
            }
            
        }
    }

    RowLayout {

        // Widgets na direita

        anchors.right: parent.right
        anchors.rightMargin: 0
        anchors.top: topBorderStrip.bottom
        spacing: 1

        Modules.ModuleBox {
            Layout.alignment: Qt.AlignTop

            Modules.IdleInhibit {
                barWindow: window
            }
        }

        Modules.ModuleBox {
            id: wifiBox
            visible: wifi.available
            Layout.alignment: Qt.AlignTop
            contentH: wifi.implicitHeight

            Modules.Wifi {
                id: wifi
                onExpandedChanged: {
                    if (expanded) {
                        power.closeConfirmation()
                        volume.expanded = false
                        clock.pinned = false
                        clock.expanded = false
                    }
                }
            }
        }

        Modules.ModuleBox {
            id: batteryBox
            visible: battery.available
            Layout.alignment: Qt.AlignTop

            Modules.Battery {
                id: battery
            }
        }

        Modules.ModuleBox {
            id: volumeBox
            Layout.alignment: Qt.AlignTop
            contentH: volume.implicitHeight
            Layout.preferredHeight: contentH

            Modules.Volume {
                id: volume
                onExpandedChanged: {
                    if (expanded) {
                        wifi.expanded = false
                        power.closeConfirmation()
                        clock.pinned = false
                        clock.expanded = false
                    }
                }
            }
        }

        Modules.ModuleBox {
            id: trayBox
            Layout.alignment: Qt.AlignTop
            Modules.Tray { id: tray }
        }

        Modules.ModuleBox {
            id: powerBox
            Layout.alignment: Qt.AlignTop
            contentH: power.implicitHeight
            Modules.Power {
                id: power
                barWindow: window
                onConfirmationOpenChanged: {
                    if (confirmationOpen) {
                        wifi.expanded = false
                        volume.expanded = false
                        clock.pinned = false
                        clock.expanded = false
                    }
                }
            }
        }
    }

}
