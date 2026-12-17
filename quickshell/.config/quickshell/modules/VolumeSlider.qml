import QtQuick

// Barra de volume da barra, da pílula e do mixer. Não muda o volume sozinha:
// avisa o valor pedido em moved() e quem usa decide o que fazer.
Item {
    id: slider

    property real value: 0
    property bool muted: false
    property bool interactive: true
    // Anima o preenchimento (a pílula, que só mostra mudanças vindas de fora).
    property bool animated: false
    property alias areaName: area.objectName
    readonly property bool hovered: area.containsMouse
    readonly property bool pressed: area.pressed
    signal moved(real value)

    implicitWidth: 80
    implicitHeight: 14

    Rectangle {
        id: track
        width: parent.width
        height: 6
        anchors.verticalCenter: parent.verticalCenter
        radius: height / 2
        color: Theme.hoverColor

        Rectangle {
            width: track.width * Math.max(0, Math.min(1, slider.value))
            height: parent.height
            radius: height / 2
            color: Theme.foregroundColor
            opacity: slider.muted ? 0.4 : 1

            Behavior on width {
                enabled: slider.animated
                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
            }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: slider.interactive
        hoverEnabled: true
        // Arrastar o volume não pode rolar a lista do mixer.
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => slider.moved(mouse.x / track.width)
        onPositionChanged: mouse => {
            if (pressed) slider.moved(mouse.x / track.width)
        }
        onWheel: wheel => {
            if (wheel.angleDelta.y !== 0)
                slider.moved(slider.value + (wheel.angleDelta.y > 0 ? 0.02 : -0.02))
        }
    }
}
