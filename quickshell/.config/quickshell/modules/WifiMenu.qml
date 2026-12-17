pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell.Networking
import "." as Modules

Item {
    id: root

    required property var controller
    implicitHeight: content.implicitHeight

    Connections {
        target: root.controller
        function onPasswordCleared() {
            passwordInput.clear()
            enterpriseForm.clearPassword()
        }
        function onEnterpriseReset() { enterpriseForm.reset() }
        function onEnterpriseLoaded(profile) { enterpriseForm.loadProfile(profile) }
    }

    component ActionButton: Rectangle {
        id: button
        property string text
        signal clicked()
        implicitWidth: label.implicitWidth + 20
        implicitHeight: 28
        radius: 4
        color: buttonArea.containsMouse ? Theme.hoverColor : "transparent"
        border.color: Theme.hoverColor
        opacity: enabled ? 1 : 0.4

        Text {
            id: label
            anchors.centerIn: parent
            text: button.text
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

    ColumnLayout {
        id: content
        width: parent.width
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                Layout.fillWidth: true
                text: root.controller.details
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.foregroundColor
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 1
            }

            ActionButton {
                objectName: "wifiPowerButton"
                text: root.controller.wifiEnabled ? "Desligar" : "Ligar"
                enabled: root.controller.hardwareEnabled
                onClicked: root.controller.toggleWifi()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Theme.hoverColor
        }

        Text {
            visible: root.controller.wifiEnabled
            text: "Redes disponíveis"
            color: Theme.foregroundColor
            opacity: 0.65
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 2
        }

        ListView {
            id: networkList
            objectName: "wifiNetworkList"
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 216)
            visible: root.controller.wifiEnabled && count > 0
            model: root.controller.wifiEnabled ? root.controller.visibleNetworks : []
            spacing: 4
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: Controls.ScrollBar { }

            delegate: Rectangle {
                id: networkRow
                required property var modelData
                width: networkList.width
                height: 50
                radius: 4
                color: rowArea.containsMouse || modelData.connected ? Theme.hoverColor : "transparent"

                MouseArea {
                    id: rowArea
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !root.controller.busy
                    cursorShape: networkRow.modelData.connected ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onClicked: root.controller.selectNetwork(networkRow.modelData)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 10

                    Text {
                        text: root.controller.iconFor(networkRow.modelData.signalStrength * 100)
                        color: Theme.foregroundColor
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            Layout.fillWidth: true
                            text: networkRow.modelData.name || "Rede oculta"
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: Theme.foregroundColor
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize - 1
                        }
                        Text {
                            Layout.fillWidth: true
                            readonly property bool selected: root.controller.selectedNetwork?.name === networkRow.modelData.name
                            text: root.controller.forgettingNetwork === networkRow.modelData ? "Esquecendo…"
                                : networkRow.modelData.connected ? "Conectado"
                                : selected && root.controller.busy ? "Conectando…"
                                : networkRow.modelData.known ? "Rede salva"
                                : root.controller.isEnterprise(networkRow.modelData) ? "Corporativa · 802.1X"
                                : networkRow.modelData.security === WifiSecurityType.Open ? "Rede aberta" : "Protegida"
                            color: Theme.foregroundColor
                            opacity: 0.6
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize - 3
                        }
                    }

                    Text {
                        text: networkRow.modelData.connected ? "" : Math.round(networkRow.modelData.signalStrength * 100) + "%"
                        color: Theme.foregroundColor
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize - 2
                    }

                    ActionButton {
                        objectName: "wifiForgetButton"
                        text: "Esquecer"
                        visible: networkRow.modelData.known
                        enabled: !root.controller.busy && !networkRow.modelData.stateChanging
                        onClicked: root.controller.forgetNetwork(networkRow.modelData)
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            visible: root.controller.wifiEnabled && networkList.count === 0
            text: "Procurando redes próximas…"
            wrapMode: Text.WordWrap
            color: Theme.foregroundColor
            opacity: 0.65
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 1
        }

        Modules.WifiEnterprise {
            id: enterpriseForm
            Layout.fillWidth: true
            controller: root.controller
            visible: root.controller.enterpriseRequired && root.controller.wifiEnabled
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: root.controller.passwordRequired && root.controller.wifiEnabled
            spacing: 8

            Text {
                Layout.fillWidth: true
                text: "Senha de " + (root.controller.selectedNetwork?.name || "rede oculta")
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.foregroundColor
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 1
            }

            Controls.TextField {
                id: passwordInput
                objectName: "wifiPasswordInput"
                Layout.fillWidth: true
                implicitHeight: 32
                echoMode: TextInput.Password
                placeholderText: "Senha da rede"
                color: Theme.foregroundColor
                placeholderTextColor: Theme.foregroundColor
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 1
                selectByMouse: true
                background: Rectangle {
                    radius: 4
                    color: "transparent"
                    border.color: passwordInput.activeFocus ? Theme.foregroundColor : Theme.hoverColor
                }
                onVisibleChanged: {
                    if (visible && root.controller.expanded) forceActiveFocus()
                    else clear()
                }
                onAccepted: {
                    if (text.length > 0 && !root.controller.busy) root.controller.connectSelected(text)
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignRight
                spacing: 8
                ActionButton {
                    text: "Cancelar"
                    onClicked: root.controller.cancelPassword()
                }
                ActionButton {
                    objectName: "wifiConnectButton"
                    text: "Conectar"
                    enabled: passwordInput.text.length > 0 && !root.controller.busy
                    onClicked: root.controller.connectSelected(passwordInput.text)
                }
            }
        }

        Text {
            Layout.fillWidth: true
            visible: root.controller.errorMessage.length > 0
            text: root.controller.errorMessage
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            color: Theme.dangerColor
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 2
        }
    }
}
