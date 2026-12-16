import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower

Rectangle {
    id: root

    radius: 4
    color: Theme.backgroundColor
    visible: available

    property int padding: 12
    property bool expanded: false

    // Simula a bateria para conferir o módulo em máquinas sem bateria física.
    property bool demoMode: false
    property real demoPercentage: 20
    property bool demoCharging: true
    property int demoRemainingTime: 7200 // Segundos; 0 oculta a estimativa.

    readonly property UPowerDevice battery: UPower.displayDevice
    readonly property bool available: demoMode || (battery.ready && battery.isLaptopBattery && battery.isPresent)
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
    readonly property bool lowBattery: available && discharging && charge <= 0.2
    readonly property color statusColor: lowBattery ? Theme.dangerColor : Theme.foregroundColor
    readonly property real remainingTime: {
        if (!charging && !discharging) return 0
        if (demoMode) return Math.max(0, demoRemainingTime)
        return charging ? battery.timeToFull : battery.timeToEmpty
    }
    readonly property string statusText: {
        switch (batteryState) {
        case UPowerDeviceState.Charging:
            return "Carregando"
        case UPowerDeviceState.Discharging:
            return "Em uso"
        case UPowerDeviceState.Empty:
            return "Sem carga"
        case UPowerDeviceState.FullyCharged:
            return "Carga completa"
        case UPowerDeviceState.PendingCharge:
            return "Carga pausada"
        case UPowerDeviceState.PendingDischarge:
            return "Na bateria"
        default:
            return "Estado desconhecido"
        }
    }
    readonly property string details: percentage + "% · " + statusText
                                     + (remainingTime > 0 ? " · " + formatTime(remainingTime) : "")

    implicitWidth: layout.implicitWidth + padding * 2
    implicitHeight: 28

    onAvailableChanged: {
        if (!available) {
            collapseTimer.stop()
            root.expanded = false
        }
    }

    function iconFor(level, isCharging) {
        if (isCharging) return "󰂄"
        if (level <= 0.1) return ""
        if (level <= 0.35) return ""
        if (level <= 0.6) return ""
        if (level <= 0.85) return ""
        return ""
    }

    function formatTime(seconds) {
        const minutes = Math.ceil(seconds / 60)
        const hours = Math.floor(minutes / 60)
        const remainder = minutes % 60
        if (hours === 0) return minutes + "min"
        return hours + "h" + (remainder > 0 ? " " + remainder + "min" : "")
    }

    Timer {
        id: collapseTimer
        interval: 200
        onTriggered: root.expanded = false
    }

    RowLayout {
        id: layout
        anchors.centerIn: parent
        spacing: 8

        Item {
            Layout.preferredWidth: root.expanded ? detailsText.implicitWidth : 0
            Layout.preferredHeight: detailsText.implicitHeight
            visible: Layout.preferredWidth > 0
            clip: true

            Behavior on Layout.preferredWidth {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            Text {
                id: detailsText
                anchors.verticalCenter: parent.verticalCenter
                text: root.details
                color: root.statusColor
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize

                Behavior on color {
                    ColorAnimation { duration: 150 }
                }
            }
        }

        Text {
            text: root.iconFor(root.charge, root.charging)
            color: root.statusColor
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            Layout.alignment: Qt.AlignVCenter

            Behavior on color {
                ColorAnimation { duration: 150 }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton

        onEntered: {
            collapseTimer.stop()
            root.expanded = true
        }
        onExited: collapseTimer.start()
    }
}
