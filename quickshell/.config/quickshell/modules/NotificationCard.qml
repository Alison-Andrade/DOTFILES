pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import Quickshell.Services.Notifications
import "." as Modules

// Uma notificação: ícone, app, título, texto e ações. Serve para os popups
// (popup: true, com fundo e borda próprios) e para a lista da central.
Rectangle {
    id: root

    required property Notification notification
    property bool popup: false
    readonly property bool hovered: hoverHandler.hovered

    // A notificação pode ser destruída durante a animação de saída: tudo usa "?.".
    readonly property bool critical: notification?.urgency === NotificationUrgency.Critical
    readonly property var defaultAction: NotificationService.defaultAction(notification)
    readonly property var buttons: (notification?.actions ?? []).filter(a => a.identifier !== "default" && a.text)
    readonly property string iconSource: NotificationService.iconSource(notification)
    readonly property string body: (notification?.body ?? "").replace(/\n/g, "<br>")

    signal activated()

    implicitHeight: layout.implicitHeight + 20
    radius: 6
    color: popup ? Theme.backgroundColor : hovered ? Theme.hoverColor : "transparent"
    border.width: 1
    border.color: critical ? Theme.dangerColor : popup ? "#333338" : Theme.hoverColor

    Behavior on color { ColorAnimation { duration: 120 } }

    HoverHandler { id: hoverHandler }

    // Esquerdo executa a ação padrão; o do meio fecha.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: root.defaultAction || root.popup ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) {
                NotificationService.dismiss(root.notification)
            } else {
                NotificationService.activate(root.notification)
                root.activated()
            }
        }
    }

    RowLayout {
        id: layout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 10
        spacing: 10

        Item {
            Layout.alignment: Qt.AlignTop
            Layout.preferredWidth: 36
            Layout.preferredHeight: 36

            IconImage {
                id: icon
                anchors.fill: parent
                visible: root.iconSource !== "" && status !== Image.Error
                source: root.iconSource
                asynchronous: true
            }

            Text {
                anchors.centerIn: parent
                visible: !icon.visible
                text: String.fromCodePoint(0xf009a)
                color: root.critical ? Theme.dangerColor : Theme.foregroundColor
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize + 6
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    Layout.fillWidth: true
                    text: root.notification?.appName || "Notificação"
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.foregroundColor
                    opacity: 0.6
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 3
                }

                Text {
                    text: NotificationService.timeText(root.notification)
                    color: Theme.foregroundColor
                    opacity: 0.6
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 3
                }

                Rectangle {
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20
                    radius: 4
                    color: closeArea.containsMouse ? Theme.hoverColor : "transparent"

                    Accessible.role: Accessible.Button
                    Accessible.name: "Fechar notificação"
                    Accessible.onPressAction: NotificationService.dismiss(root.notification)

                    Text {
                        anchors.centerIn: parent
                        text: String.fromCodePoint(0xf0156)
                        color: Theme.foregroundColor
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize - 2
                    }

                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: NotificationService.dismiss(root.notification)
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                visible: text !== ""
                text: root.notification?.summary ?? ""
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                color: root.critical ? Theme.dangerColor : Theme.foregroundColor
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 1
                font.bold: true
            }

            Text {
                Layout.fillWidth: true
                visible: text !== ""
                text: root.body
                textFormat: Text.StyledText
                wrapMode: Text.Wrap
                maximumLineCount: root.popup ? 4 : 3
                elide: Text.ElideRight
                color: Theme.foregroundColor
                linkColor: Theme.accentColor
                opacity: 0.85
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 2
                onLinkActivated: link => Qt.openUrlExternally(link)
            }

            Flow {
                Layout.fillWidth: true
                Layout.topMargin: 4
                visible: root.buttons.length > 0
                spacing: 6

                Repeater {
                    model: root.buttons

                    Modules.MenuButton {
                        required property NotificationAction modelData
                        // A ação é destruída junto com a notificação, antes do botão.
                        text: modelData?.text ?? ""
                        onClicked: {
                            NotificationService.invoke(root.notification, modelData)
                            root.activated()
                        }
                    }
                }
            }
        }
    }
}
