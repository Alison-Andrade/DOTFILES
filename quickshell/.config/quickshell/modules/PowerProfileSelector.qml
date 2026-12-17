pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower

// Perfil de energia do power-profiles-daemon. Recolhido, mostra o perfil atual;
// com o mouse em cima, abre os três perfis para escolher. A roda do mouse alterna entre eles.
Rectangle {
    id: root

    radius: 4
    color: Theme.backgroundColor

    property bool expanded: false
    property int hoveredProfile: -1

    readonly property var glyphs: ({
        saver: String.fromCodePoint(0xf0f86),
        balanced: String.fromCodePoint(0xf0f85),
        performance: String.fromCodePoint(0xf04c5)
    })

    readonly property var profiles: [
        { value: PowerProfile.PowerSaver, label: "Economia", icon: glyphs.saver },
        { value: PowerProfile.Balanced, label: "Equilibrado", icon: glyphs.balanced },
        { value: PowerProfile.Performance, label: "Desempenho", icon: glyphs.performance }
    ].filter(p => p.value !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile)

    readonly property int current: PowerProfiles.profile
    // O daemon segura o modo desempenho quando o notebook esquenta ou está no colo.
    readonly property bool degraded: current === PowerProfile.Performance
        && PowerProfiles.degradationReason !== PerformanceDegradationReason.None
    readonly property var shown: profiles.find(p => p.value === hoveredProfile)
        ?? profiles.find(p => p.value === current) ?? profiles[0]
    readonly property string details: shown.label
        + (degraded && shown.value === current ? " (limitado)" : "")

    implicitWidth: layout.implicitWidth + 8
    implicitHeight: 28

    function select(value) {
        if (value !== PowerProfiles.profile) PowerProfiles.profile = value
    }

    function step(delta) {
        const index = root.profiles.findIndex(p => p.value === root.current)
        const next = Math.max(0, Math.min(root.profiles.length - 1, index + delta))
        root.select(root.profiles[next].value)
    }

    component ProfileButton: Rectangle {
        id: button

        required property var profile
        property bool selected: false

        implicitWidth: 28
        implicitHeight: 28
        width: 28
        height: 28
        radius: 4
        color: buttonArea.containsMouse ? Theme.hoverColor : "transparent"

        Behavior on color { ColorAnimation { duration: 150 } }

        Accessible.role: Accessible.RadioButton
        Accessible.name: "Perfil de energia: " + button.profile.label
        Accessible.checkable: true
        Accessible.checked: button.selected
        Accessible.onPressAction: root.select(button.profile.value)

        Text {
            anchors.centerIn: parent
            text: button.profile.icon
            // Fora do equilibrado, o ícone atual usa a cor de destaque, como o IdleInhibit ativo.
            color: button.selected && root.degraded ? Theme.dangerColor
                : button.selected && button.profile.value !== PowerProfile.Balanced ? Theme.accentColor
                : Theme.foregroundColor
            opacity: button.selected || buttonArea.containsMouse ? 1 : 0.55
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
        }

        MouseArea {
            id: buttonArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: button.selected ? Qt.ArrowCursor : Qt.PointingHandCursor
            onContainsMouseChanged: {
                if (containsMouse) root.hoveredProfile = button.profile.value
                else if (root.hoveredProfile === button.profile.value) root.hoveredProfile = -1
            }
            onClicked: root.select(button.profile.value)
        }
    }

    Timer {
        id: collapseTimer
        interval: 200
        onTriggered: root.expanded = false
    }

    HoverHandler {
        id: hoverHandler
        onHoveredChanged: {
            if (hovered) {
                collapseTimer.stop()
                root.expanded = true
            } else {
                root.hoveredProfile = -1
                collapseTimer.start()
            }
        }
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            if (event.angleDelta.y !== 0) root.step(event.angleDelta.y > 0 ? 1 : -1)
        }
    }

    RowLayout {
        id: layout
        anchors.centerIn: parent
        spacing: 0

        Item {
            Layout.preferredWidth: root.expanded ? detailsText.implicitWidth + 8 : 0
            Layout.preferredHeight: 28
            visible: Layout.preferredWidth > 0
            clip: true

            Behavior on Layout.preferredWidth {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            Text {
                id: detailsText
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 4
                text: root.details
                color: root.degraded && root.shown.value === root.current ? Theme.dangerColor : Theme.foregroundColor
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
            }
        }

        // As outras opções abrem à esquerda; o perfil atual fica fixo na ponta direita,
        // embaixo do cursor, para um clique logo após o hover não trocar de perfil.
        Repeater {
            model: root.profiles.filter(p => p.value !== root.current)

            delegate: Item {
                id: option

                required property var modelData

                Layout.preferredWidth: root.expanded ? 28 : 0
                Layout.preferredHeight: 28
                visible: Layout.preferredWidth > 0
                clip: true

                Behavior on Layout.preferredWidth {
                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                }

                ProfileButton {
                    profile: option.modelData
                }
            }
        }

        ProfileButton {
            profile: root.profiles.find(p => p.value === root.current) ?? root.profiles[0]
            selected: true
        }
    }
}
