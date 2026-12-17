import QtQuick

// Botão com borda dos menus da barra (mesmo visual do ActionButton do NetworkMenu).
Rectangle {
    id: button

    property string text
    property bool selected: false
    property bool danger: false
    signal clicked()

    implicitWidth: label.implicitWidth + 20
    implicitHeight: 28
    radius: 4
    color: selected || buttonArea.containsMouse ? Theme.hoverColor : "transparent"
    border.color: selected ? Theme.accentColor : danger ? Theme.dangerColor : Theme.hoverColor
    opacity: enabled ? 1 : 0.4

    Accessible.role: Accessible.Button
    Accessible.name: button.text
    Accessible.onPressAction: button.clicked()

    Text {
        id: label
        anchors.centerIn: parent
        text: button.text
        textFormat: Text.PlainText
        color: button.danger ? Theme.dangerColor : Theme.foregroundColor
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
