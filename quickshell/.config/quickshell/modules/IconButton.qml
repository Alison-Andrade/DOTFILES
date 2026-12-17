import QtQuick

// Botão quadrado só com ícone, que pode se recolher para largura zero.
Rectangle {
    id: button

    property string icon
    property string name
    property bool shown: true
    property bool highlighted: false
    property color iconColor: Theme.foregroundColor
    readonly property bool hovered: area.containsMouse
    signal clicked()

    implicitHeight: 28
    implicitWidth: shown ? 28 : 0
    clip: true
    visible: implicitWidth > 0
    radius: 4
    color: hovered || highlighted ? Theme.hoverColor : "transparent"

    Accessible.role: Accessible.Button
    Accessible.name: button.name
    Accessible.onPressAction: button.clicked()

    Behavior on implicitWidth {
        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
    }
    Behavior on color { ColorAnimation { duration: 150 } }

    Text {
        anchors.centerIn: parent
        text: button.icon
        color: button.iconColor
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
