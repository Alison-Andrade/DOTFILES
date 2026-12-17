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
    WlrLayershell.keyboardFocus: network.expanded || volume.expanded || bluetooth.expanded
        || power.confirmationOpen || (clock.expanded && clock.pinned)
        ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    mask: Region {
        item: barInteractiveArea
        Region { item: clockBox }
        Region { item: networkBox }
        Region { item: bluetoothBox }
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
        // O menu do tray só existe aberto.
        windows: [window, tray.menuWindow].filter(w => w)
        menus: [
            { item: clockBox, open: clock.expanded, close: () => {
                clock.pinned = false
                clock.expanded = false
            } },
            { item: networkBox, open: network.expanded, close: () => network.expanded = false },
            { item: bluetoothBox, open: bluetooth.expanded, close: () => bluetooth.expanded = false },
            { item: batteryBox, open: battery.expanded, close: () => battery.expanded = false },
            { item: volumeBox, open: volume.expanded, close: () => volume.expanded = false },
            { item: trayBox, open: tray.menuOpen, close: () => tray.closeMenu() },
            { item: powerBox, open: power.expanded || power.confirmationOpen, close: () => {
                power.closeConfirmation()
                power.expanded = false
            } }
        ]
    }

    // Abrir um menu fecha os demais.
    function closeMenusExcept(opened) {
        if (opened !== clock) {
            clock.pinned = false
            clock.expanded = false
        }
        if (opened !== network) network.expanded = false
        if (opened !== volume) volume.expanded = false
        if (opened !== bluetooth) bluetooth.expanded = false
        if (opened !== power) power.closeConfirmation()
    }

    GlobalShortcut {
        name: "toggleNotifications"
        onPressed: {
            if (Hyprland.focusedMonitor === window.hyprMonitor) {
                clock.toggleNotifications()
            }
        }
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
                onExpandedChanged: if (expanded) window.closeMenusExcept(clock)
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

            Modules.PowerProfileSelector {}
        }

        Modules.ModuleBox {
            Layout.alignment: Qt.AlignTop

            Modules.IdleInhibit {
                barWindow: window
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
                onExpandedChanged: if (expanded) window.closeMenusExcept(volume)
            }
        }

        Modules.ModuleBox {
            id: trayBox
            Layout.alignment: Qt.AlignTop
            Modules.Tray { id: tray }
        }

        Modules.ModuleBox {
            id: bluetoothBox
            visible: bluetooth.available
            Layout.alignment: Qt.AlignTop
            contentH: bluetooth.implicitHeight

            Modules.Bluetooth {
                id: bluetooth
                onExpandedChanged: if (expanded) window.closeMenusExcept(bluetooth)
            }
        }

        Modules.ModuleBox {
            id: networkBox
            Layout.alignment: Qt.AlignTop
            contentH: network.implicitHeight

            Modules.Network {
                id: network
                onExpandedChanged: if (expanded) window.closeMenusExcept(network)
            }
        }

        Modules.ModuleBox {
            id: powerBox
            Layout.alignment: Qt.AlignTop
            contentH: power.implicitHeight
            Modules.Power {
                id: power
                barWindow: window
                onConfirmationOpenChanged: if (confirmationOpen) window.closeMenusExcept(power)
            }
        }
    }

}
