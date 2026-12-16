import QtQuick

Rectangle {
    id: root

    radius: 4
    color: mouseArea.containsMouse ? Theme.hoverColor : Theme.backgroundColor
    implicitWidth: 28
    implicitHeight: 28

    readonly property bool active: NightLightService.active
    readonly property bool hovered: mouseArea.containsMouse
    readonly property color statusColor: NightLightService.error !== ""
        ? Theme.dangerColor : (active ? Theme.accentColor : Theme.foregroundColor)
    readonly property string details: NightLightService.error !== ""
        ? NightLightService.error
        : "Luz noturna: " + (active ? NightLightService.temperature + " K" : "desativada")

    Accessible.role: Accessible.Button
    Accessible.name: root.details
    Accessible.onPressAction: NightLightService.toggle()

    Behavior on color { ColorAnimation { duration: 150 } }

    Text {
        anchors.centerIn: parent
        text: root.active ? "󰖔" : "󰖨"
        color: root.statusColor
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize

        Behavior on color { ColorAnimation { duration: 150 } }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        enabled: !NightLightService.stopping
        onClicked: NightLightService.toggle()
    }
}
