pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import "." as Modules

Item {
    id: root

    required property var controller
    implicitHeight: content.implicitHeight

    ColumnLayout {
        id: content
        width: parent.width
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                Layout.fillWidth: true
                text: root.controller.deviceName(root.controller.sink)
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.foregroundColor
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 1
            }

            Rectangle {
                implicitWidth: muteLabel.implicitWidth + 20
                implicitHeight: 28
                radius: 4
                enabled: root.controller.sink?.ready ?? false
                opacity: enabled ? 1 : 0.4
                color: muteArea.containsMouse ? Theme.hoverColor : "transparent"
                border.color: Theme.hoverColor

                Text {
                    id: muteLabel
                    anchors.centerIn: parent
                    text: root.controller.muted ? "Ativar som" : "Silenciar"
                    color: Theme.foregroundColor
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 1
                }

                MouseArea {
                    id: muteArea
                    objectName: "volumeMuteArea"
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.controller.toggleMute()
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Theme.hoverColor
        }

        Text {
            text: "Dispositivos de saída"
            color: Theme.foregroundColor
            opacity: 0.65
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 2
        }

        ListView {
            id: deviceList
            objectName: "volumeDeviceList"
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 216)
            visible: count > 0
            model: root.controller.outputNodes
            spacing: 4
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: Controls.ScrollBar { }

            delegate: Rectangle {
                id: deviceRow
                required property var modelData
                readonly property bool selected: modelData === root.controller.sink
                width: deviceList.width
                height: 50
                radius: 4
                color: rowArea.containsMouse || selected ? Theme.hoverColor : "transparent"
                opacity: modelData.ready ? 1 : 0.5

                MouseArea {
                    id: rowArea
                    objectName: "volumeDeviceArea"
                    anchors.fill: parent
                    enabled: deviceRow.modelData.ready
                    hoverEnabled: true
                    cursorShape: deviceRow.selected ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onClicked: root.controller.selectOutput(deviceRow.modelData)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 10

                    Text {
                        text: ""
                        color: Theme.foregroundColor
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            Layout.fillWidth: true
                            text: root.controller.deviceName(deviceRow.modelData)
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: Theme.foregroundColor
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize - 1
                        }

                        Text {
                            text: deviceRow.selected ? "Em uso"
                                : deviceRow.modelData.ready ? "Selecionar saída" : "Carregando…"
                            color: Theme.foregroundColor
                            opacity: 0.6
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize - 3
                        }
                    }

                    Text {
                        visible: deviceRow.selected
                        text: ""
                        color: Theme.foregroundColor
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize - 2
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            visible: deviceList.count === 0
            text: "Nenhum dispositivo de saída disponível"
            wrapMode: Text.WordWrap
            color: Theme.foregroundColor
            opacity: 0.65
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 1
        }

        // Mixer: volume de cada aplicativo
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Theme.hoverColor
        }

        Text {
            text: "Aplicativos"
            color: Theme.foregroundColor
            opacity: 0.65
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 2
        }

        ListView {
            id: streamList
            objectName: "volumeStreamList"
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 216)
            visible: count > 0
            model: root.controller.mixerStreams
            spacing: 4
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: Controls.ScrollBar { }
            delegate: Modules.VolumeStreamRow {
                controller: root.controller
                width: streamList.width
            }
        }

        Text {
            Layout.fillWidth: true
            visible: streamList.count === 0
            text: "Nenhum aplicativo tocando áudio"
            wrapMode: Text.WordWrap
            color: Theme.foregroundColor
            opacity: 0.65
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 1
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Theme.hoverColor
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 30
            radius: 4
            color: mixerArea.containsMouse ? Theme.hoverColor : "transparent"
            border.color: Theme.hoverColor

            Accessible.role: Accessible.Button
            Accessible.name: "Abrir pavucontrol"
            Accessible.onPressAction: root.controller.openMixer()

            Text {
                anchors.centerIn: parent
                text: "󰒓  Abrir pavucontrol"
                color: Theme.foregroundColor
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 1
            }

            MouseArea {
                id: mixerArea
                objectName: "volumeMixerArea"
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.controller.openMixer()
            }
        }
    }
}
