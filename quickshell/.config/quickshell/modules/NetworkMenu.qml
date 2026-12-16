pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell.Networking
import "." as Modules

Item {
    id: root

    required property var controller
    readonly property alias wifi: wifiSection
    implicitHeight: content.implicitHeight

    readonly property var primary: NetworkService.primary
    readonly property var tailscale: NetworkService.tailscale
    readonly property var warp: NetworkService.warp
    readonly property bool busy: NetworkService.pendingAction !== ""
    readonly property bool tailscaleUp: NetworkService.tailscaleUp
    property bool showPeers: false

    readonly property var glyphs: ({
        copy: String.fromCodePoint(0xf018f),
        check: String.fromCodePoint(0xf012c),
        alert: String.fromCodePoint(0xf0026),
        lan: String.fromCodePoint(0xf0317),
        cloud: String.fromCodePoint(0xf11f2),
        key: String.fromCodePoint(0xf0dd6),
        chevronDown: String.fromCodePoint(0xf0140),
        chevronRight: String.fromCodePoint(0xf0142)
    })

    function typeLabel(type) {
        switch (type) {
        case "ethernet": return "Cabeada"
        case "wifi": return "Wi-Fi"
        case "bridge": return "Bridge"
        case "": return ""
        default: return type
        }
    }

    function pending(prefix) {
        return NetworkService.pendingAction.startsWith(prefix)
    }

    function tailscaleDetails() {
        const ts = root.tailscale
        switch (ts?.state) {
        case "Running":
            return "Conectado · " + ts.ip + (ts.exitNode ? " · saída por " + ts.exitNode.name : "")
        case "Stopped": return "Desligado"
        case "NeedsLogin": return "Precisa de login"
        case "NeedsMachineAuth": return "Aguardando aprovação do administrador"
        case "Starting": return "Iniciando…"
        case "Unavailable": return "Serviço parado"
        default: return ts?.state ?? ""
        }
    }

    function warpDetails(status) {
        switch (status) {
        case "Connected": return "Conectado"
        case "Disconnected": return "Desconectado"
        case "Connecting": return "Conectando…"
        case "Unavailable": return "Serviço parado"
        default: return status
        }
    }

    component ActionButton: Rectangle {
        id: button
        property string text
        property bool selected: false
        signal clicked()
        implicitWidth: label.implicitWidth + 20
        implicitHeight: 28
        radius: 4
        color: selected || buttonArea.containsMouse ? Theme.hoverColor : "transparent"
        border.color: selected ? Theme.accentColor : Theme.hoverColor
        opacity: enabled ? 1 : 0.4

        Text {
            id: label
            anchors.centerIn: parent
            text: button.text
            textFormat: Text.PlainText
            color: Theme.foregroundColor
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 1
        }
        MouseArea {
            id: buttonArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: button.clicked()
        }
    }

    component SectionTitle: Text {
        color: Theme.foregroundColor
        opacity: 0.65
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize - 2
    }

    component Separator: Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: Theme.hoverColor
    }

    // Linha "rótulo  valor"; clicar copia o valor.
    component InfoRow: Rectangle {
        id: info
        property string label
        property string value
        Layout.fillWidth: true
        visible: value.length > 0
        implicitHeight: 24
        radius: 4
        color: infoArea.containsMouse ? Theme.hoverColor : "transparent"

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            spacing: 8

            Text {
                Layout.preferredWidth: 64
                text: info.label
                color: Theme.foregroundColor
                opacity: 0.6
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 2
            }
            Text {
                Layout.fillWidth: true
                text: info.value
                textFormat: Text.PlainText
                elide: Text.ElideMiddle
                color: Theme.foregroundColor
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 2
            }
            Text {
                text: NetworkService.copied === info.value ? root.glyphs.check
                    : infoArea.containsMouse ? root.glyphs.copy : ""
                color: Theme.foregroundColor
                opacity: 0.8
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 2
            }
        }

        MouseArea {
            id: infoArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: NetworkService.copy(info.value)
        }
    }

    // Ícone, título, detalhe e um botão opcional à direita.
    component DeviceRow: RowLayout {
        id: row
        property string icon
        property string title
        property string details
        property string actionText
        property bool actionEnabled: true
        signal action()
        Layout.fillWidth: true
        spacing: 10

        Text {
            Layout.preferredWidth: 18
            horizontalAlignment: Text.AlignHCenter
            text: row.icon
            color: Theme.foregroundColor
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Text {
                Layout.fillWidth: true
                text: row.title
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.foregroundColor
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 1
            }
            Text {
                Layout.fillWidth: true
                visible: text.length > 0
                text: row.details
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.foregroundColor
                opacity: 0.6
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 3
            }
        }
        ActionButton {
            visible: row.actionText.length > 0
            text: row.actionText
            enabled: row.actionEnabled
            onClicked: row.action()
        }
    }

    ColumnLayout {
        id: content
        width: parent.width
        spacing: 10

        // Conexão principal: a interface por onde sai o tráfego de internet.
        DeviceRow {
            icon: root.controller.icon
            title: root.primary?.connection
                || (root.controller.wifiConnected ? root.wifi.ssid : "")
                || (root.controller.online ? "Conectado" : "Sem conexão")
            details: root.primary
                ? [root.typeLabel(root.primary.type), root.primary.device].filter(s => s).join(" · ")
                : root.controller.connecting ? "Conectando…"
                : root.controller.online ? "" : "Nenhuma rede ativa"
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.controller.limited
            spacing: 10

            Text {
                Layout.fillWidth: true
                text: root.glyphs.alert + "  " + (root.controller.portal
                    ? "A rede pede login para liberar a internet."
                    : "Conectado, mas sem acesso à internet.")
                wrapMode: Text.WordWrap
                color: Theme.dangerColor
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 2
            }
            ActionButton {
                visible: root.controller.portal
                text: "Fazer login"
                onClicked: {
                    NetworkService.openUrl("http://neverssl.com")
                    root.controller.expanded = false
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: root.primary !== null
            spacing: 0

            InfoRow { label: "IPv4"; value: root.primary?.ipv4 ?? "" }
            InfoRow { label: "IPv6"; value: root.primary?.ipv6?.[0] ?? "" }
            InfoRow { label: "Gateway"; value: root.primary?.gateway ?? "" }
            InfoRow { label: "DNS"; value: (root.primary?.dns ?? []).slice(0, 2).join(", ") }
        }

        // Rede cabeada
        Separator { visible: wiredColumn.visible }

        ColumnLayout {
            id: wiredColumn
            Layout.fillWidth: true
            visible: root.controller.wiredDevices.length > 0
            spacing: 8

            SectionTitle { text: "Cabeada" }

            Repeater {
                model: root.controller.wiredDevices

                DeviceRow {
                    id: wiredRow
                    required property WiredDevice modelData
                    icon: modelData.hasLink ? root.controller.glyphs.ethernet : root.controller.glyphs.cableOff
                    title: modelData.name
                    details: {
                        if (!modelData.hasLink) return "Cabo desconectado"
                        if (modelData.state === ConnectionState.Connecting) return "Conectando…"
                        if (modelData.connected) {
                            const speed = root.controller.formatSpeed(modelData.linkSpeed)
                            return "Conectado" + (speed ? " · " + speed : "")
                        }
                        return "Cabo conectado · sem conexão ativa"
                    }
                }
            }
        }

        // Wi-Fi: o mesmo menu do módulo antigo, embutido.
        Separator { visible: wifiSection.visible }
        SectionTitle { visible: wifiSection.visible; text: "Wi-Fi" }

        Modules.Wifi {
            id: wifiSection
            Layout.fillWidth: true
            embedded: true
            expanded: root.controller.expanded
            onCloseRequested: root.controller.expanded = false
        }

        // VPN
        Separator { visible: vpnColumn.visible }

        ColumnLayout {
            id: vpnColumn
            Layout.fillWidth: true
            visible: root.tailscale !== null || root.warp !== null || NetworkService.vpns.length > 0
            spacing: 8

            SectionTitle { text: "VPN" }

            DeviceRow {
                visible: root.tailscale !== null
                icon: root.glyphs.lan
                title: "Tailscale"
                details: root.tailscaleDetails()
                actionText: root.pending("tailscale up") || root.pending("tailscale down") ? "…"
                    : root.tailscale?.state === "Running" ? "Desligar"
                    : root.tailscale?.state === "Stopped" ? "Ligar"
                    : root.tailscale?.state === "NeedsLogin" && root.tailscale.authUrl ? "Entrar" : ""
                actionEnabled: !root.busy
                onAction: {
                    const state = root.tailscale.state
                    if (state === "NeedsLogin") {
                        NetworkService.openUrl(root.tailscale.authUrl)
                        root.controller.expanded = false
                    } else {
                        NetworkService.run(["tailscale", state === "Running" ? "down" : "up"])
                    }
                }
            }

            // Exit node: por qual dispositivo o tráfego de internet sai.
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 28
                visible: root.tailscaleUp && (root.tailscale?.exitNodes.length ?? 0) > 0
                spacing: 6

                SectionTitle { text: "Saída para a internet" }

                Flow {
                    Layout.fillWidth: true
                    spacing: 6

                    ActionButton {
                        text: "Direta"
                        selected: !root.tailscale?.exitNode
                        enabled: !root.busy
                        onClicked: if (!selected) NetworkService.run(["tailscale", "exit-node"])
                    }

                    Repeater {
                        model: root.tailscale?.exitNodes ?? []

                        ActionButton {
                            required property var modelData
                            text: modelData.name
                            selected: root.tailscale?.exitNode?.ip === modelData.ip
                            enabled: !root.busy && modelData.online
                            onClicked: if (!selected) NetworkService.run(["tailscale", "exit-node", modelData.ip])
                        }
                    }
                }
            }

            // Dispositivos da tailnet; clicar copia o IP.
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 28
                visible: root.tailscaleUp && (root.tailscale?.peers.length ?? 0) > 0
                spacing: 4

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 24
                    radius: 4
                    color: peersToggle.containsMouse ? Theme.hoverColor : "transparent"

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        readonly property var peers: root.tailscale?.peers ?? []
                        text: (root.showPeers ? root.glyphs.chevronDown : root.glyphs.chevronRight) + " Dispositivos · "
                            + peers.filter(p => p.online).length + " de " + peers.length + " online"
                        color: Theme.foregroundColor
                        opacity: 0.8
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize - 2
                    }

                    MouseArea {
                        id: peersToggle
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.showPeers = !root.showPeers
                    }
                }

                ListView {
                    id: peerList
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(contentHeight, 168)
                    visible: root.showPeers
                    model: root.showPeers ? (root.tailscale?.peers ?? []) : []
                    spacing: 2
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Controls.ScrollBar.vertical: Controls.ScrollBar { }

                    delegate: Rectangle {
                        id: peerRow
                        required property var modelData
                        width: peerList.width
                        height: 24
                        radius: 4
                        color: peerArea.containsMouse ? Theme.hoverColor : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            spacing: 8

                            Rectangle {
                                implicitWidth: 6
                                implicitHeight: 6
                                radius: 3
                                color: peerRow.modelData.online ? Theme.accentColor : Theme.hoverColor
                            }
                            Text {
                                Layout.fillWidth: true
                                text: peerRow.modelData.name
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: Theme.foregroundColor
                                opacity: peerRow.modelData.online ? 1 : 0.55
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize - 2
                            }
                            Text {
                                text: NetworkService.copied === peerRow.modelData.ip ? root.glyphs.check + " copiado"
                                    : peerRow.modelData.ip
                                textFormat: Text.PlainText
                                color: Theme.foregroundColor
                                opacity: 0.6
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize - 3
                            }
                        }

                        MouseArea {
                            id: peerArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: NetworkService.copy(peerRow.modelData.ip)
                        }
                    }
                }
            }

            DeviceRow {
                visible: root.warp !== null
                icon: root.glyphs.cloud
                title: "Cloudflare WARP"
                details: root.warpDetails(root.warp?.status ?? "")
                actionText: root.pending("warp") ? "…"
                    : root.warp?.status === "Connected" || root.warp?.status === "Connecting" ? "Desconectar"
                    : root.warp?.status === "Disconnected" ? "Conectar" : ""
                actionEnabled: !root.busy
                onAction: NetworkService.run(["warp", root.warp.status === "Disconnected" ? "connect" : "disconnect"])
            }

            Repeater {
                model: NetworkService.vpns

                DeviceRow {
                    required property var modelData
                    icon: root.glyphs.key
                    title: modelData.name
                    details: (modelData.type === "wireguard" ? "WireGuard" : "VPN")
                        + (modelData.active ? " · conectada" : "")
                    actionText: root.pending("vpn " + (modelData.active ? "down " : "up ") + modelData.uuid) ? "…"
                        : modelData.active ? "Desconectar" : "Conectar"
                    actionEnabled: !root.busy
                    onAction: NetworkService.run(["vpn", modelData.active ? "down" : "up", modelData.uuid])
                }
            }
        }

        Text {
            Layout.fillWidth: true
            visible: NetworkService.error.length > 0
            text: NetworkService.error
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            color: Theme.dangerColor
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 2
        }
    }
}
