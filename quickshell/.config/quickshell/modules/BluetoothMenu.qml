pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell.Bluetooth
import "." as Modules

Item {
    id: root

    required property var controller
    implicitHeight: content.implicitHeight

    readonly property var adapter: controller.adapter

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

    // Linha de um dispositivo: ícone, nome, estado e os botões de ação.
    component DeviceRow: Rectangle {
        id: row

        required property BluetoothDevice modelData
        readonly property BluetoothDevice device: modelData
        readonly property bool known: device.paired || device.bonded
        readonly property bool busy: device.pairing
            || device.state === BluetoothDeviceState.Connecting
            || device.state === BluetoothDeviceState.Disconnecting

        width: ListView.view ? ListView.view.width : implicitWidth
        implicitHeight: 50
        radius: 4
        color: rowHover.hovered || device.connected ? Theme.hoverColor : "transparent"

        HoverHandler { id: rowHover }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 10

            Text {
                Layout.preferredWidth: 18
                horizontalAlignment: Text.AlignHCenter
                text: root.controller.deviceIcon(row.device)
                color: row.device.connected ? Theme.accentColor : Theme.foregroundColor
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    text: row.device.name
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.foregroundColor
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 1
                }

                Text {
                    Layout.fillWidth: true
                    text: {
                        const d = row.device
                        if (d.pairing) return "Pareando…"
                        if (d.state === BluetoothDeviceState.Connecting) return "Conectando…"
                        if (d.state === BluetoothDeviceState.Disconnecting) return "Desconectando…"
                        if (d.connected) {
                            const battery = root.controller.batteryText(d)
                            return "Conectado" + (battery ? " · bateria " + battery : "")
                        }
                        return row.known ? "Pareado" : "Disponível"
                    }
                    elide: Text.ElideRight
                    color: Theme.foregroundColor
                    opacity: 0.6
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 3
                }
            }

            // Esquecer aparece só com o mouse em cima, para não poluir a lista.
            Modules.MenuButton {
                visible: row.known && rowHover.hovered && !row.busy
                text: "Esquecer"
                danger: true
                onClicked: root.controller.forget(row.device)
            }

            Modules.MenuButton {
                text: row.busy ? "…" : !row.known ? "Parear" : row.device.connected ? "Desconectar" : "Conectar"
                enabled: !row.busy
                onClicked: {
                    if (row.known) root.controller.toggleConnection(row.device)
                    else root.controller.pair(row.device)
                }
            }
        }
    }

    ColumnLayout {
        id: content
        width: parent.width
        spacing: 10

        // Adaptador: nome, estado e o interruptor.
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    text: root.adapter?.name || "Adaptador Bluetooth"
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.foregroundColor
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 1
                }

                Text {
                    text: {
                        if (root.controller.blocked) return "Bloqueado pelo sistema (rfkill)"
                        switch (root.adapter?.state) {
                        case BluetoothAdapterState.Enabling: return "Ligando…"
                        case BluetoothAdapterState.Disabling: return "Desligando…"
                        case BluetoothAdapterState.Enabled: {
                            const count = root.controller.connectedDevices.length
                            return count === 0 ? "Ligado" : count === 1 ? "1 dispositivo conectado"
                                : count + " dispositivos conectados"
                        }
                        default: return "Desligado"
                        }
                    }
                    color: root.controller.blocked ? Theme.dangerColor : Theme.foregroundColor
                    opacity: root.controller.blocked ? 1 : 0.6
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 3
                }
            }

            Modules.MenuButton {
                text: root.controller.blocked ? "Desbloquear" : root.controller.powered ? "Desligar" : "Ligar"
                selected: root.controller.powered
                enabled: !root.controller.switching
                onClicked: root.controller.setPowered(!root.controller.powered)
            }
        }

        Text {
            Layout.fillWidth: true
            visible: root.controller.error.length > 0
            text: root.controller.error
            wrapMode: Text.WordWrap
            color: Theme.dangerColor
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 2
        }

        // Dispositivos pareados
        Separator { visible: pairedColumn.visible }

        ColumnLayout {
            id: pairedColumn
            Layout.fillWidth: true
            visible: root.controller.powered && root.controller.pairedDevices.length > 0
            spacing: 6

            SectionTitle { text: "Meus dispositivos" }

            ListView {
                objectName: "bluetoothPairedList"
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(contentHeight, 216)
                model: root.controller.pairedDevices
                spacing: 4
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Controls.ScrollBar.vertical: Controls.ScrollBar { }
                delegate: DeviceRow {}
            }
        }

        // Procurar dispositivos novos
        Separator { visible: root.controller.powered }

        RowLayout {
            Layout.fillWidth: true
            visible: root.controller.powered
            spacing: 10

            SectionTitle {
                Layout.fillWidth: true
                text: root.controller.discovering ? "Procurando dispositivos…" : "Outros dispositivos"
            }

            Modules.MenuButton {
                text: root.controller.discovering ? "Parar" : "Procurar"
                selected: root.controller.discovering
                onClicked: root.controller.setDiscovering(!root.controller.discovering)
            }
        }

        ListView {
            objectName: "bluetoothAvailableList"
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 216)
            visible: root.controller.powered && count > 0
            model: root.controller.availableDevices
            spacing: 4
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: Controls.ScrollBar { }
            delegate: DeviceRow {}
        }

        Text {
            Layout.fillWidth: true
            visible: root.controller.powered && root.controller.discovering
                && root.controller.availableDevices.length === 0
            text: "Coloque o dispositivo em modo de pareamento."
            wrapMode: Text.WordWrap
            color: Theme.foregroundColor
            opacity: 0.65
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 2
        }

        Separator {}

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 30
            radius: 4
            color: managerArea.containsMouse ? Theme.hoverColor : "transparent"
            border.color: Theme.hoverColor

            Accessible.role: Accessible.Button
            Accessible.name: "Abrir o Blueman"
            Accessible.onPressAction: root.controller.openManager()

            Text {
                anchors.centerIn: parent
                text: "󰒓  Abrir o Blueman"
                color: Theme.foregroundColor
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 1
            }

            MouseArea {
                id: managerArea
                objectName: "bluetoothManagerArea"
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.controller.openManager()
            }
        }
    }
}
