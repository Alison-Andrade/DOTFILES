import QtQuick
import QtQuick.Layouts
import Quickshell

PopupWindow {
    id: popup

    property Item anchorItem
    property QsMenuHandle menu
    property bool opened: false

    color: "transparent"
    visible: false
    // O MenuDismissArea da barra controla o foco e o clique fora do menu.
    grabFocus: false

    anchor {
        item: anchorItem
        edges: Edges.Bottom | Edges.Left
        gravity: Edges.Bottom | Edges.Right
    }

    implicitHeight: background.implicitHeight
    implicitWidth: background.implicitWidth

    onVisibleChanged: if (!visible) popup.opened = false

    function open() {
        closeTimer.stop()
        visible = true
        opened = true
        Qt.callLater(() => {
            if (popup.opened) background.forceActiveFocus()
        })
    }

    function close() {
        opened = false
        closeTimer.restart()
    }

    Timer {
        id: closeTimer
        interval: 150
        onTriggered: popup.visible = false
    }

    QsMenuOpener {
        id: opener
        menu: popup.menu
    }

    Rectangle {
        id: background

        focus: true
        Keys.onEscapePressed: popup.close()

        radius: 6
        implicitHeight: column.implicitHeight + 8
        implicitWidth: column.implicitWidth + 8

        color: Theme.backgroundColor

        transformOrigin: Item.Top
        scale: popup.opened ? 1 : 0.85
        opacity: popup.opened ? 1 : 0

        Behavior on scale {
            NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
        }
        Behavior on opacity {
            NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
        }

        ColumnLayout {
            id: column
            anchors.centerIn: parent
            spacing: 2

            Repeater {
                model: opener.children

                delegate: Item {
                    id: entryRoot
                    required property QsMenuEntry modelData

                    Layout.fillWidth: true
                    Layout.preferredHeight: modelData.isSeparator ? 9 : 26
                    Layout.preferredWidth: rowText.implicitWidth + 16

                    Rectangle {
                        visible: entryRoot.modelData.isSeparator
                        anchors.centerIn: parent
                        width: parent.width - 8
                        height: 1
                        color: Theme.hoverColor
                    }

                    Rectangle {
                        visible: !entryRoot.modelData.isSeparator
                        anchors.fill: parent
                        radius: 4
                        color: hoverArea.containsMouse ? Theme.hoverColor : "transparent"


                        Text {
                            id: rowText
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 8
                            text: entryRoot.modelData.text
                            color: entryRoot.modelData.enabled ? Theme.foregroundColor : Theme.hoverColor
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            id: hoverArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: entryRoot.modelData.enabled && !entryRoot.modelData.isSeparator

                            onClicked: {
                                entryRoot.modelData.triggered()
                                popup.close()
                            }
                        }
                    }

                }
            }
        }
    }
}
