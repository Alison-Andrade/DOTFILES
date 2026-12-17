import QtQuick
import Quickshell
import Quickshell.Bluetooth
import "." as Modules

// Módulo de Bluetooth da barra: ícone com o estado do adaptador e um menu para ligar,
// procurar, parear e conectar dispositivos. Some da barra quando não há adaptador.
FocusScope {
    id: root

    property int padding: 12
    property int expandedWidth: 360
    property bool expanded: false
    clip: true

    readonly property var glyphs: ({
        on: String.fromCodePoint(0xf00af),
        connected: String.fromCodePoint(0xf00b1),
        off: String.fromCodePoint(0xf00b2),
        headphones: String.fromCodePoint(0xf02cb),
        speaker: String.fromCodePoint(0xf04c3),
        mouse: String.fromCodePoint(0xf037d),
        keyboard: String.fromCodePoint(0xf030c),
        phone: String.fromCodePoint(0xf011c),
        computer: String.fromCodePoint(0xf0322),
        display: String.fromCodePoint(0xf0379),
        watch: String.fromCodePoint(0xf0589)
    })

    readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null
    readonly property bool powered: adapter?.enabled ?? false
    readonly property bool blocked: adapter?.state === BluetoothAdapterState.Blocked
    readonly property bool switching: adapter?.state === BluetoothAdapterState.Enabling
        || adapter?.state === BluetoothAdapterState.Disabling
    readonly property bool discovering: adapter?.discovering ?? false

    readonly property var devices: adapter ? adapter.devices.values : []
    readonly property var connectedDevices: devices.filter(d => d.connected)
    // Pareados primeiro os conectados; disponíveis só os que anunciam um nome.
    readonly property var pairedDevices: devices.filter(d => d.paired || d.bonded)
        .sort((a, b) => (b.connected - a.connected) || a.name.localeCompare(b.name))
    readonly property var availableDevices: devices.filter(d => !d.paired && !d.bonded && d.deviceName !== "")
        .sort((a, b) => a.name.localeCompare(b.name))

    // Dispositivo em pareamento pelo menu: ao terminar, ele é conectado.
    property BluetoothDevice pairingDevice: null
    property string error: ""

    readonly property string icon: !powered ? glyphs.off
        : connectedDevices.length > 0 ? glyphs.connected : glyphs.on

    readonly property real targetWidth: expanded ? expandedWidth : iconRow.implicitWidth + padding * 2
    readonly property real targetHeight: expanded ? menu.y + menu.implicitHeight + 12 : 28
    implicitWidth: targetWidth
    implicitHeight: targetHeight

    Behavior on implicitWidth {
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }
    Behavior on implicitHeight {
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }

    onAvailableChanged: if (!available) root.expanded = false
    onExpandedChanged: {
        if (expanded) {
            root.forceActiveFocus()
        } else {
            root.error = ""
            root.setDiscovering(false)
        }
    }
    Keys.onEscapePressed: root.expanded = false

    function deviceIcon(device) {
        const name = device?.icon ?? ""
        if (name.startsWith("audio-head")) return glyphs.headphones
        if (name.startsWith("audio")) return glyphs.speaker
        if (name === "input-mouse" || name === "input-tablet") return glyphs.mouse
        if (name === "input-keyboard") return glyphs.keyboard
        if (name === "phone") return glyphs.phone
        if (name === "computer") return glyphs.computer
        if (name === "video-display") return glyphs.display
        if (name === "watch") return glyphs.watch
        return glyphs.on
    }

    function batteryText(device) {
        return device?.batteryAvailable ? Math.round(device.battery * 100) + "%" : ""
    }

    function setPowered(on) {
        if (!root.adapter) return
        root.error = ""
        if (on && root.blocked) {
            // Bloqueio por software (rfkill): o BlueZ só liga depois de desbloquear.
            Quickshell.execDetached(["rfkill", "unblock", "bluetooth"])
            return
        }
        root.adapter.enabled = on
    }

    function setDiscovering(on) {
        if (root.adapter && root.adapter.enabled && root.adapter.discovering !== on)
            root.adapter.discovering = on
    }

    function toggleConnection(device) {
        root.error = ""
        if (device.connected) device.disconnect()
        else device.connect()
    }

    function pair(device) {
        root.error = ""
        root.pairingDevice = device
        device.trusted = true
        device.pair()
    }

    function forget(device) {
        if (root.pairingDevice === device) root.pairingDevice = null
        device.forget()
    }

    function openManager() {
        Quickshell.execDetached(["blueman-manager"])
        root.expanded = false
    }

    Connections {
        target: root.pairingDevice
        function onPairedChanged() {
            if (!root.pairingDevice?.paired) return
            root.pairingDevice.connect()
            root.pairingDevice = null
        }
        function onPairingChanged() {
            const device = root.pairingDevice
            if (!device || device.pairing || device.paired) return
            root.error = "Não foi possível parear com " + device.name + "."
            root.pairingDevice = null
        }
    }

    Item {
        width: parent.width
        height: 28

        Text {
            opacity: root.expanded ? Math.max(0, Math.min(1, (root.width - 120) / (root.expandedWidth - 120))) : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 100 } }
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: "Bluetooth"
            color: Theme.foregroundColor
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            font.bold: true
        }

        Rectangle {
            width: iconRow.implicitWidth + root.padding * 2
            height: 28
            anchors.right: parent.right
            radius: 4
            color: iconArea.containsMouse ? Theme.hoverColor : "transparent"

            Row {
                id: iconRow
                anchors.centerIn: parent
                spacing: 4

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.icon
                    color: root.blocked ? Theme.dangerColor : Theme.foregroundColor
                    opacity: root.powered ? 1 : 0.6
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }
            }

            MouseArea {
                id: iconArea
                objectName: "bluetoothIconArea"
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                // Botão direito liga e desliga sem abrir o menu.
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) root.setPowered(!root.powered)
                    else root.expanded = !root.expanded
                }
            }
        }
    }

    // Carregado só aberto e durante o fade de saída: fechado, o menu não ocupa memória.
    Loader {
        id: menu
        x: 12
        y: 36
        width: root.expandedWidth - 24
        active: root.expanded || opacity > 0
        opacity: root.expanded ? Math.max(0, Math.min(1, (root.width - 120) / (root.expandedWidth - 120))) : 0
        visible: opacity > 0
        enabled: root.expanded
        Behavior on opacity { NumberAnimation { duration: 100 } }

        sourceComponent: Modules.BluetoothMenu {
            controller: root
        }
    }
}
