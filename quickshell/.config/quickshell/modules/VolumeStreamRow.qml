pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

// Um aplicativo no mixer do VolumeMenu: ícone (clique silencia), nome, o que está tocando e o volume.
Item {
    id: row

    required property var controller
    required property var modelData
    readonly property var node: modelData
    readonly property bool muted: node?.audio?.muted ?? false
    readonly property real volume: node?.audio?.volume ?? 0
    readonly property string iconSource: row.controller.streamIcon(node)
    readonly property string details: row.controller.streamDetails(node)

    implicitHeight: 48
    opacity: node?.ready ? 1 : 0.5

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 4
        anchors.rightMargin: 4
        spacing: 10

        Rectangle {
            Layout.preferredWidth: 30
            Layout.preferredHeight: 30
            radius: 4
            color: muteArea.containsMouse ? Theme.hoverColor : "transparent"

            Accessible.role: Accessible.Button
            Accessible.name: (row.muted ? "Ativar som de " : "Silenciar ") + row.controller.streamName(row.node)
            Accessible.onPressAction: row.controller.toggleStreamMute(row.node)

            IconImage {
                id: appIcon
                anchors.centerIn: parent
                implicitSize: 22
                visible: row.iconSource !== "" && status !== Image.Error
                source: row.iconSource
                asynchronous: true
                opacity: row.muted ? 0.35 : 1
            }

            Text {
                anchors.centerIn: parent
                visible: !appIcon.visible
                text: String.fromCodePoint(0xf075a)
                color: Theme.foregroundColor
                opacity: row.muted ? 0.35 : 1
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
            }

            MouseArea {
                id: muteArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: row.controller.toggleStreamMute(row.node)
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            Text {
                Layout.fillWidth: true
                text: row.controller.streamName(row.node) + (row.details ? " · " + row.details : "")
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.foregroundColor
                opacity: row.muted ? 0.5 : 1
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 2
            }

            VolumeSlider {
                Layout.fillWidth: true
                Layout.preferredHeight: 14
                value: row.volume
                muted: row.muted
                onMoved: value => row.controller.setStreamVolume(row.node, value)
            }
        }

        Text {
            Layout.preferredWidth: percentMetrics.advanceWidth
            horizontalAlignment: Text.AlignRight
            text: row.muted ? VolumeOsdState.iconFor(0, true) : Math.round(row.volume * 100) + "%"
            color: Theme.foregroundColor
            opacity: row.muted ? 0.6 : 1
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 2

            TextMetrics {
                id: percentMetrics
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 2
                text: "100%"
            }
        }
    }
}
