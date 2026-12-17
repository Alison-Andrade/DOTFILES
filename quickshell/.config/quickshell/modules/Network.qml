import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Networking
import Quickshell.Widgets
import "." as Modules

// Módulo de rede da barra: um ícone para cabo, Wi-Fi ou sem conexão, com selo de VPN,
// e um menu com detalhes da conexão, rede cabeada, Wi-Fi e VPNs.
FocusScope {
    id: root

    property int padding: 12
    property int expandedWidth: 360
    property bool expanded: false
    clip: true

    readonly property var glyphs: ({
        ethernet: String.fromCodePoint(0xf0200),
        cableOff: String.fromCodePoint(0xf0202),
        pending: String.fromCodePoint(0xf031a),
        offline: String.fromCodePoint(0xf0c9b),
        vpn: String.fromCodePoint(0xf099d),
        alert: String.fromCodePoint(0xf0026)
    })

    // Fora do menu: o ícone da barra e uma conexão em andamento seguem com o menu fechado.
    readonly property alias wifi: wifiController
    readonly property var wiredDevices: Networking.devices.values.filter(d => d.type === DeviceType.Wired)
    readonly property WiredDevice wired: wiredDevices.find(d => d.connected)
        ?? wiredDevices.find(d => d.hasLink) ?? wiredDevices[0] ?? null
    readonly property bool wiredConnected: wired?.connected ?? false
    readonly property bool wifiConnected: wifi?.connected ?? false
    readonly property bool connecting: wired?.state === ConnectionState.Connecting || wifi?.status === "connecting"
    // Uma bridge ou outra interface que o Quickshell não lista também conta como conectada.
    readonly property bool online: wiredConnected || wifiConnected || NetworkService.primary !== null
    readonly property bool limited: online && (Networking.connectivity === NetworkConnectivity.Portal
        || Networking.connectivity === NetworkConnectivity.Limited
        || Networking.connectivity === NetworkConnectivity.None)
    readonly property bool portal: online && Networking.connectivity === NetworkConnectivity.Portal

    readonly property string icon: {
        if (wiredConnected) return glyphs.ethernet
        if (wifiConnected) return wifi.icon
        if (connecting) return glyphs.pending
        if (online) return glyphs.ethernet
        if (wifi?.available) return wifi.icon
        if (wired) return glyphs.cableOff
        return glyphs.offline
    }

    // Com cabo, a barra mostra o mesmo ícone do nm-applet, tirado do tema de ícones (Vimix).
    readonly property bool themeIcon: icon === glyphs.ethernet

    readonly property real targetWidth: expanded ? expandedWidth : iconRow.implicitWidth + padding * 2
    readonly property real targetHeight: expanded ? menu.y + menu.implicitHeight + 12 : 28
    implicitWidth: targetWidth
    implicitHeight: targetHeight

    Behavior on implicitWidth {
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }
    Behavior on implicitHeight {
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }

    onExpandedChanged: {
        NetworkService.watch(expanded)
        if (expanded) {
            root.forceActiveFocus()
        } else {
            NetworkService.error = ""
        }
    }
    Component.onDestruction: {
        if (expanded) NetworkService.watch(false)
    }
    Keys.onEscapePressed: root.expanded = false

    function formatSpeed(mbps) {
        if (!mbps) return ""
        return mbps >= 1000 ? (mbps / 1000).toLocaleString(Qt.locale(), "f", mbps % 1000 ? 1 : 0) + " Gbps"
            : mbps + " Mbps"
    }

    Item {
        width: parent.width
        height: 28

        Text {
            opacity: root.expanded ? Math.max(0, Math.min(1, (root.width - 120) / (root.expandedWidth - 120))) : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 100 } }
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: "Rede"
            color: Theme.foregroundColor
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            font.bold: true
        }

        Rectangle {
            width: iconRow.implicitWidth + root.padding * 2
            height: 28
            anchors.right: parent.right
            radius: 4
            color: iconArea.containsMouse ? Theme.hoverColor : "transparent"

            Row {
                id: iconRow
                anchors.centerIn: parent
                spacing: 2

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !root.themeIcon
                    text: root.icon
                    color: root.limited ? Theme.dangerColor : Theme.foregroundColor
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }

                IconImage {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.themeIcon
                    implicitSize: 16
                    source: Quickshell.iconPath("nm-device-wired")
                    // Internet limitada: pinta o ícone com a cor de alerta, como o glifo faria.
                    layer.enabled: root.limited
                    layer.effect: MultiEffect {
                        colorization: 1
                        colorizationColor: Theme.dangerColor
                    }
                }

                // Selo: o tráfego de internet está passando por uma VPN.
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: NetworkService.vpnActive
                    text: root.glyphs.vpn
                    color: Theme.foregroundColor
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 3
                }
            }

            MouseArea {
                id: iconArea
                objectName: "networkIconArea"
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.expanded = !root.expanded
            }
        }
    }

    Modules.Wifi {
        id: wifiController
        expanded: root.expanded
        onCloseRequested: root.expanded = false
    }

    // Carregado só aberto e durante o fade de saída: fechado, o menu não ocupa memória.
    Loader {
        id: menu
        x: 12
        y: 36
        width: root.expandedWidth - 24
        active: root.expanded || opacity > 0
        opacity: root.expanded ? Math.max(0, Math.min(1, (root.width - 120) / (root.expandedWidth - 120))) : 0
        visible: opacity > 0
        enabled: root.expanded
        Behavior on opacity { NumberAnimation { duration: 100 } }

        sourceComponent: Modules.NetworkMenu {
            controller: root
        }
    }
}
