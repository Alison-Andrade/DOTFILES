pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower

// Energia: a bateria (quando há) e o perfil do power-profiles-daemon num só módulo.
// Recolhido, mostra a bateria ou, sem ela, o perfil atual. Com o mouse em cima, abre os
// detalhes e os perfis à esquerda; o ícone da ponta direita não sai de baixo do cursor,
// para um clique logo após o hover não trocar de perfil. A roda do mouse alterna o perfil.
Rectangle {
    id: root

    radius: 4
    color: Theme.backgroundColor

    property bool expanded: false
    property int hoveredProfile: -1

    // Simula a bateria para conferir o módulo em máquinas sem bateria física.
    property bool demoMode: false
    property real demoPercentage: 20
    property bool demoCharging: true
    property int demoRemainingTime: 7200 // Segundos; 0 oculta a estimativa.

    // --- Bateria ---

    readonly property UPowerDevice battery: UPower.displayDevice
    readonly property bool hasBattery: demoMode || (battery.ready && battery.isLaptopBattery && battery.isPresent)
    readonly property real charge: Math.max(0, Math.min(1, demoMode ? demoPercentage / 100 : battery.percentage))
    readonly property int percentage: Math.round(charge * 100)
    readonly property int batteryState: {
        if (!demoMode) return battery.state
        if (demoCharging) return UPowerDeviceState.Charging
        if (charge >= 1) return UPowerDeviceState.FullyCharged
        if (charge <= 0) return UPowerDeviceState.Empty
        return UPowerDeviceState.Discharging
    }
    readonly property bool charging: batteryState === UPowerDeviceState.Charging
    readonly property bool discharging: batteryState === UPowerDeviceState.Discharging
                                        || batteryState === UPowerDeviceState.PendingDischarge
                                        || batteryState === UPowerDeviceState.Empty
    readonly property bool lowBattery: hasBattery && discharging && charge <= 0.2
    readonly property real remainingTime: {
        if (!charging && !discharging) return 0
        if (demoMode) return Math.max(0, demoRemainingTime)
        return charging ? battery.timeToFull : battery.timeToEmpty
    }
    readonly property string batteryStatus: {
        switch (batteryState) {
        case UPowerDeviceState.Charging: return "Carregando"
        case UPowerDeviceState.Discharging: return "Em uso"
        case UPowerDeviceState.Empty: return "Sem carga"
        case UPowerDeviceState.FullyCharged: return "Carga completa"
        case UPowerDeviceState.PendingCharge: return "Carga pausada"
        case UPowerDeviceState.PendingDischarge: return "Na bateria"
        default: return "Estado desconhecido"
        }
    }
    // No hover, só a carga e o tempo restante: o ícone já diz se está carregando.
    readonly property string batterySummary: percentage + "%"
                                             + (remainingTime > 0 ? " · " + formatTime(remainingTime) : "")
    readonly property string batteryDetails: percentage + "% · " + batteryStatus
                                             + (remainingTime > 0 ? " · " + formatTime(remainingTime) : "")

    // --- Perfil de energia ---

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
    readonly property var currentProfile: profiles.find(p => p.value === current) ?? profiles[0]
    // O daemon segura o modo desempenho quando o notebook esquenta ou está no colo.
    readonly property bool degraded: current === PowerProfile.Performance
        && PowerProfiles.degradationReason !== PerformanceDegradationReason.None

    function profileLabel(profile) {
        return profile.label + (degraded && profile.value === current ? " (limitado)" : "")
    }

    // Com o mouse num perfil, o texto mostra o nome dele; senão, a bateria ou, sem ela,
    // o perfil atual (com bateria, o atual já aparece com contorno entre os botões).
    readonly property string details: {
        const hovered = profiles.find(p => p.value === hoveredProfile)
        if (hovered) return profileLabel(hovered)
        return hasBattery ? batterySummary : profileLabel(currentProfile)
    }
    readonly property color detailsColor: lowBattery && hoveredProfile === -1 ? Theme.dangerColor
        : degraded && (hoveredProfile === -1 || hoveredProfile === current) ? Theme.dangerColor
        : Theme.foregroundColor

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

    function batteryIcon(level, isCharging) {
        if (isCharging) return String.fromCodePoint(0xf0084)
        if (level <= 0.1) return String.fromCodePoint(0xf244)
        if (level <= 0.35) return String.fromCodePoint(0xf243)
        if (level <= 0.6) return String.fromCodePoint(0xf242)
        if (level <= 0.85) return String.fromCodePoint(0xf241)
        return String.fromCodePoint(0xf240)
    }

    function formatTime(seconds) {
        const minutes = Math.ceil(seconds / 60)
        const hours = Math.floor(minutes / 60)
        const remainder = minutes % 60
        if (hours === 0) return minutes + "min"
        return hours + "h" + (remainder > 0 ? " " + remainder + "min" : "")
    }

    // Fora do equilibrado, o ícone do perfil atual usa a cor de destaque, como o "manter ativo" ligado.
    function profileColor(profile, selected) {
        if (selected && root.degraded) return Theme.dangerColor
        if (selected && profile.value !== PowerProfile.Balanced) return Theme.accentColor
        return Theme.foregroundColor
    }

    component ProfileButton: Rectangle {
        id: button

        required property var profile
        property bool selected: false
        // Com a bateria na ponta, os três perfis ficam à mostra e o atual ganha contorno.
        property bool outlined: false

        implicitWidth: 28
        implicitHeight: 28
        width: 28
        height: 28
        radius: 4
        color: buttonArea.containsMouse ? Theme.hoverColor : "transparent"
        border.width: outlined && selected ? 1 : 0
        border.color: Theme.accentColor

        Behavior on color { ColorAnimation { duration: 150 } }

        Accessible.role: Accessible.RadioButton
        Accessible.name: "Perfil de energia: " + button.profile.label
        Accessible.checkable: true
        Accessible.checked: button.selected
        Accessible.onPressAction: root.select(button.profile.value)

        Text {
            anchors.centerIn: parent
            text: button.profile.icon
            color: root.profileColor(button.profile, button.selected)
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
                color: root.detailsColor
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize

                Behavior on color { ColorAnimation { duration: 150 } }
            }
        }

        // Com bateria, os três perfis; sem ela, só os outros (o atual fica na ponta).
        Repeater {
            model: root.hasBattery ? root.profiles : root.profiles.filter(p => p.value !== root.current)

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
                    selected: option.modelData.value === root.current
                    outlined: root.hasBattery
                }
            }
        }

        // Recolhido com bateria: um perfil fora do equilibrado aparece como selo ao lado dela.
        Item {
            readonly property bool shown: root.hasBattery && !root.expanded
                && root.current !== PowerProfile.Balanced
            Layout.preferredWidth: shown ? profileBadge.implicitWidth + 6 : 0
            Layout.preferredHeight: 28
            visible: Layout.preferredWidth > 0
            clip: true

            Behavior on Layout.preferredWidth {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            Text {
                id: profileBadge
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                text: root.currentProfile.icon
                color: root.profileColor(root.currentProfile, true)
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 2
            }
        }

        // Ponta direita: a bateria ou, sem ela, o perfil atual.
        Item {
            visible: root.hasBattery
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28

            Accessible.role: Accessible.StaticText
            Accessible.name: "Bateria: " + root.batteryDetails

            Text {
                anchors.centerIn: parent
                text: root.batteryIcon(root.charge, root.charging)
                color: root.lowBattery ? Theme.dangerColor : Theme.foregroundColor
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize

                Behavior on color { ColorAnimation { duration: 150 } }
            }
        }

        ProfileButton {
            visible: !root.hasBattery
            profile: root.currentProfile
            selected: true
        }
    }
}
