import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import "." as Modules

FocusScope {
    id: root

    visible: available

    property int padding: 12
    property int expandedWidth: 340
    property bool expanded: false
    // Embutido no menu de rede: sem ícone nem cabeçalho próprios; quem embute
    // controla expanded e fecha o menu ao receber closeRequested.
    property bool embedded: false
    signal closeRequested()
    clip: true

    // Estados de demonstração: connected, connecting, disconnecting,
    // disconnected, disabled, blocked e unavailable.
    property bool demoMode: false
    property string demoState: "connected"
    property string demoSsid: "Minha rede"
    property int demoSignalStrength: 75
    property string demoConnectedSsid: ""
    property int demoConnectedStrength: -1
    property var demoForgottenNetworks: []

    property var selectedNetwork: null
    property bool passwordRequired: false
    property bool enterpriseRequired: false
    property var enterpriseProfile: null
    property bool connectionPending: false
    property var forgettingNetwork: null
    property string errorMessage: ""
    readonly property bool busy: connectionPending || forgettingNetwork !== null
        || enterpriseProcess.running || (selectedNetwork?.stateChanging ?? false)
    readonly property bool enterpriseLoading: enterpriseProcess.running && enterpriseProcess.action === "inspect"
    readonly property bool wifiEnabled: demoMode
        ? demoState !== "disabled" && demoState !== "blocked" && demoState !== "unavailable"
        : Networking.wifiEnabled && Networking.wifiHardwareEnabled
    readonly property bool hardwareEnabled: demoMode ? demoState !== "blocked" : Networking.wifiHardwareEnabled

    readonly property ObjectModel networkDevices: Networking.devices
    readonly property WifiDevice device: {
        const devices = root.networkDevices.values.filter(d => d.type === DeviceType.Wifi)
        return devices.find(d => d.connected)
            ?? devices.find(d => d.state === ConnectionState.Connecting)
            ?? devices[0] ?? null
    }
    readonly property ObjectModel networks: device?.networks ?? null
    readonly property WifiNetwork network: networks?.values.find(n => n.connected) ?? null
    readonly property string status: {
        if (demoMode) return demoState
        if (!device) return "unavailable"
        if (!Networking.wifiHardwareEnabled) return "blocked"
        if (!Networking.wifiEnabled) return "disabled"
        if (device.state === ConnectionState.Connecting) return "connecting"
        if (device.state === ConnectionState.Disconnecting) return "disconnecting"
        if (device.connected && network) return "connected"
        return "disconnected"
    }
    readonly property bool available: status !== "unavailable"
    readonly property bool connected: status === "connected"
    readonly property string ssid: demoMode ? (demoConnectedSsid || demoSsid) : (network?.name ?? "")
    readonly property int signalStrength: Math.round(Math.max(0, Math.min(100,
        demoMode ? (demoConnectedStrength >= 0 ? demoConnectedStrength : demoSignalStrength)
                 : (network?.signalStrength ?? 0) * 100)))
    readonly property var visibleNetworks: {
        const list = demoMode ? [
            { name: demoSsid, signalStrength: demoSignalStrength / 100, security: WifiSecurityType.Wpa2Psk,
                known: true, connected: connected && ssid === demoSsid, stateChanging: false },
            { name: "Visitantes", signalStrength: 0.55, security: WifiSecurityType.Wpa2Psk,
                known: false, connected: connected && ssid === "Visitantes", stateChanging: false },
            { name: "eduroam", signalStrength: 0.65, security: WifiSecurityType.Wpa2Eap,
                known: false, connected: connected && ssid === "eduroam", stateChanging: false },
            { name: "Café", signalStrength: 0.35, security: WifiSecurityType.Open,
                known: false, connected: connected && ssid === "Café", stateChanging: false }
        ] : (networks?.values ?? [])
        const visibleList = demoMode ? list.map(n => Object.assign({}, n, {
            known: (n.known || n.connected) && !demoForgottenNetworks.includes(n.name)
        })) : list
        return visibleList.slice().sort((a, b) => Number(b.connected) - Number(a.connected)
            || b.signalStrength - a.signalStrength || a.name.localeCompare(b.name))
    }
    readonly property string details: {
        switch (status) {
        case "connected":
            return (ssid || "Rede oculta") + " · " + signalStrength + "%"
        case "connecting":
            return "Conectando…"
        case "disconnecting":
            return "Desconectando…"
        case "disabled":
            return "Wi-Fi desativado"
        case "blocked":
            return "Wi-Fi bloqueado pelo hardware"
        case "unavailable":
            return "Sem adaptador Wi-Fi"
        default:
            return "Wi-Fi desconectado"
        }
    }
    readonly property string icon: {
        if (status === "disabled" || status === "blocked" || !available) return "󰖪"
        if (!connected) return "󰤯"
        return iconFor(signalStrength)
    }

    readonly property real targetWidth: embedded ? menu.implicitWidth
        : expanded ? expandedWidth : iconText.implicitWidth + padding * 2
    readonly property real targetHeight: embedded ? menu.implicitHeight
        : expanded ? menu.y + menu.implicitHeight + 12 : 28
    implicitWidth: targetWidth
    implicitHeight: targetHeight

    Behavior on implicitWidth {
        enabled: !root.embedded
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }
    Behavior on implicitHeight {
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }

    function close() {
        if (root.embedded) root.closeRequested()
        else root.expanded = false
    }

    onAvailableChanged: {
        if (!available && !embedded) root.expanded = false
    }
    onExpandedChanged: {
        if (expanded) {
            root.forceActiveFocus()
        } else {
            root.cancelPassword()
            root.errorMessage = ""
        }
    }
    onWifiEnabledChanged: {
        if (!wifiEnabled) {
            root.finishForgetting()
            root.stopEnterpriseRequest()
            root.cancelPassword()
            root.selectedNetwork = null
            root.connectionPending = false
            connectionTimeout.stop()
            demoConnection.stop()
        }
    }
    onDemoModeChanged: {
        root.finishForgetting()
        root.demoForgottenNetworks = []
        root.stopEnterpriseRequest()
        demoConnection.stop()
        connectionTimeout.stop()
        root.connectionPending = false
        root.selectedNetwork = null
        root.cancelPassword()
        root.errorMessage = ""
    }
    Keys.onEscapePressed: root.close()

    Binding {
        target: root.device
        property: "scannerEnabled"
        value: true
        when: root.expanded && root.wifiEnabled && !root.demoMode && root.device !== null
        restoreMode: Binding.RestoreBindingOrValue
    }

    function toggleWifi() {
        root.errorMessage = ""
        if (!hardwareEnabled) return
        if (demoMode) root.demoState = wifiEnabled ? "disabled" : "disconnected"
        else Networking.wifiEnabled = !Networking.wifiEnabled
    }

    function supportsPassword(target) {
        return target && (target.security === WifiSecurityType.WpaPsk
            || target.security === WifiSecurityType.Wpa2Psk || target.security === WifiSecurityType.Sae)
    }

    function forgetNetwork(target) {
        if (!wifiEnabled || busy || !target?.known || target.stateChanging) return
        root.cancelPassword()
        root.enterpriseProfile = null
        menu.resetEnterprise()
        root.errorMessage = ""
        if (demoMode) {
            root.demoForgottenNetworks = demoForgottenNetworks.concat([target.name])
        } else {
            root.forgettingNetwork = target
            forgetTimeout.restart()
            target.forget()
        }
    }

    function finishForgetting() {
        forgetTimeout.stop()
        root.forgettingNetwork = null
    }

    function isEnterprise(target) {
        return target && (target.security === WifiSecurityType.WpaEap
            || target.security === WifiSecurityType.Wpa2Eap
            || target.security === WifiSecurityType.Wpa3SuiteB192)
    }

    function runEnterpriseRequest(action, options) {
        enterpriseProcess.action = action
        enterpriseProcess.handled = false
        enterpriseProcess.request = JSON.stringify(Object.assign({}, options, {
            action: action, ssid: selectedNetwork.name, interface: device?.name ?? ""
        }))
        enterpriseProcess.stdinEnabled = true
        enterpriseProcess.running = true
        connectionTimeout.restart()
    }

    function stopEnterpriseRequest() {
        enterpriseProcess.action = ""
        enterpriseProcess.request = ""
        enterpriseProcess.running = false
        enterpriseRetry.stop()
    }

    function requestEnterpriseCredentials() {
        root.passwordRequired = false
        root.enterpriseRequired = true
        root.enterpriseProfile = null
        menu.resetEnterprise()
        if (demoMode) root.enterpriseProfile = { uuid: "", identity: "", supported: true }
        else runEnterpriseRequest("inspect", {})
    }

    function finishEnterpriseRequest(output) {
        if (!enterpriseProcess.action) return
        enterpriseProcess.handled = true
        connectionTimeout.stop()
        root.connectionPending = false
        let result
        try { result = JSON.parse(output) }
        catch (_) { result = { ok: false, error: "Falha ao executar o suporte 802.1X. Verifique Python, PyGObject e libnm." } }
        if (enterpriseProcess.action === "inspect") {
            if (result.ok) {
                if (!result.uuid && root.selectedNetwork?.security === WifiSecurityType.Wpa3SuiteB192)
                    result.supported = false
                root.enterpriseProfile = result
                menu.loadEnterprise(result)
            } else root.errorMessage = result.error
        } else if (result.ok) {
            root.enterpriseRequired = false
            root.errorMessage = ""
        } else {
            root.errorMessage = result.error
            // A failed first attempt may already have saved a NetworkManager profile.
            enterpriseRetry.restart()
        }
    }

    function connectEnterprise(options) {
        if (!selectedNetwork || !wifiEnabled || busy || !enterpriseProfile?.supported) return
        root.errorMessage = ""
        root.enterpriseRequired = false
        root.connectionPending = true
        if (demoMode) {
            root.demoState = "connecting"
            connectionTimeout.restart()
            demoConnection.restart()
        } else runEnterpriseRequest("connect", Object.assign({}, options, { uuid: enterpriseProfile.uuid }))
        menu.clearPassword()
    }

    function editEnterpriseProfile() {
        if (demoMode || busy) return
        editorProcess.command = enterpriseProfile?.uuid
            ? ["nm-connection-editor", "--edit=" + enterpriseProfile.uuid]
            : ["nm-connection-editor", "--create", "--type=802-11-wireless"]
        editorProcess.startDetached()
        root.close()
    }

    function selectNetwork(target) {
        if (!wifiEnabled || busy || target.connected) return
        root.errorMessage = ""
        root.passwordRequired = false
        root.enterpriseRequired = false
        menu.clearPassword()
        root.selectedNetwork = target
        if (!target.known && isEnterprise(target)) {
            root.requestEnterpriseCredentials()
        } else if (!target.known && supportsPassword(target)) {
            root.passwordRequired = true
        } else if (target.known || target.security === WifiSecurityType.Open || target.security === WifiSecurityType.Owe) {
            root.connectSelected("")
        } else {
            root.errorMessage = "Configure esta rede no gerenciador de rede do sistema."
        }
    }

    function connectSelected(password) {
        if (!selectedNetwork || !wifiEnabled || busy) return
        root.errorMessage = ""
        root.passwordRequired = false
        root.connectionPending = true
        connectionTimeout.restart()
        if (demoMode) {
            root.demoState = "connecting"
            demoConnection.restart()
        } else if (password.length > 0 && supportsPassword(selectedNetwork)) {
            selectedNetwork.connectWithPsk(password)
        } else {
            selectedNetwork.connect()
        }
        menu.clearPassword()
    }

    function cancelPassword() {
        root.passwordRequired = false
        root.enterpriseRequired = false
        enterpriseRetry.stop()
        if (enterpriseProcess.action === "inspect") {
            root.stopEnterpriseRequest()
            connectionTimeout.stop()
        }
        menu.clearPassword()
        if (!root.busy) root.selectedNetwork = null
    }

    Connections {
        target: root.demoMode ? null : root.forgettingNetwork
        function onKnownChanged() {
            if (!root.forgettingNetwork?.known) root.finishForgetting()
        }
        function onDestroyed() { root.finishForgetting() }
    }

    Timer {
        id: forgetTimeout
        interval: 10000
        onTriggered: {
            root.finishForgetting()
            root.errorMessage = "Não foi possível esquecer a rede. Verifique as permissões e tente novamente."
        }
    }

    Connections {
        target: root.demoMode ? null : root.selectedNetwork
        function onConnectionFailed(reason) {
            if (enterpriseProcess.running) return
            root.connectionPending = false
            connectionTimeout.stop()
            if (reason === ConnectionFailReason.NoSecrets && root.supportsPassword(root.selectedNetwork)) {
                root.passwordRequired = true
                root.errorMessage = "Informe a senha da rede ou tente novamente."
            } else if (root.isEnterprise(root.selectedNetwork)) {
                root.errorMessage = "Verifique a identidade, a senha e a configuração da instituição."
                root.requestEnterpriseCredentials()
            } else {
                root.errorMessage = "Não foi possível conectar. Verifique a rede e tente novamente."
            }
        }
        function onConnectedChanged() {
            if (root.selectedNetwork?.connected) {
                root.connectionPending = false
                root.passwordRequired = false
                root.enterpriseRequired = false
                root.errorMessage = ""
                connectionTimeout.stop()
            }
        }
    }

    Process {
        id: enterpriseProcess
        property string action: ""
        property string request: ""
        property bool handled: false
        command: ["python3", Quickshell.shellPath("modules/wifi_enterprise.py")]
        onStarted: {
            write(request + "\n")
            request = ""
            stdinEnabled = false
        }
        stdout: StdioCollector { onStreamFinished: root.finishEnterpriseRequest(text) }
        // Deliberately keep raw library diagnostics out of the shell logs.
        stderr: StdioCollector { }
        onExited: {
            request = ""
            if (action && !handled) root.finishEnterpriseRequest("")
            action = ""
        }
    }

    Process { id: editorProcess }

    Timer {
        id: enterpriseRetry
        interval: 50
        onTriggered: {
            if (root.expanded && root.wifiEnabled && root.selectedNetwork && !enterpriseProcess.running)
                root.requestEnterpriseCredentials()
        }
    }

    function iconFor(strength) {
        if (strength <= 0) return "󰤯"
        if (strength <= 25) return "󰤟"
        if (strength <= 50) return "󰤢"
        if (strength <= 75) return "󰤥"
        return "󰤨"
    }

    Timer {
        id: connectionTimeout
        interval: 70000
        onTriggered: {
            root.stopEnterpriseRequest()
            root.connectionPending = false
            root.errorMessage = "A conexão demorou demais. Tente novamente."
        }
    }

    Timer {
        id: demoConnection
        interval: 800
        onTriggered: {
            if (!root.demoMode || !root.selectedNetwork) return
            root.demoForgottenNetworks = root.demoForgottenNetworks.filter(name => name !== root.selectedNetwork.name)
            root.demoConnectedSsid = root.selectedNetwork.name
            root.demoConnectedStrength = Math.round(root.selectedNetwork.signalStrength * 100)
            root.demoState = "connected"
            root.connectionPending = false
            connectionTimeout.stop()
        }
    }

    Item {
        width: parent.width
        height: 28
        visible: !root.embedded

        Text {
            opacity: root.expanded ? Math.max(0, Math.min(1, (root.width - 120) / (root.expandedWidth - 120))) : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 100 } }
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: "Wi-Fi"
            color: Theme.foregroundColor
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            font.bold: true
        }

        Rectangle {
            width: iconText.implicitWidth + root.padding * 2
            height: 28
            anchors.right: parent.right
            radius: 4
            color: iconArea.containsMouse ? Theme.hoverColor : "transparent"

            Text {
                id: iconText
                anchors.centerIn: parent
                text: root.icon
                color: Theme.foregroundColor
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
            }

            MouseArea {
                id: iconArea
                objectName: "wifiIconArea"
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.expanded = !root.expanded
            }
        }
    }

    Modules.WifiMenu {
        id: menu
        controller: root
        x: root.embedded ? 0 : 12
        y: root.embedded ? 0 : 36
        width: root.embedded ? root.width : root.expandedWidth - 24
        opacity: root.embedded ? 1
            : root.expanded ? Math.max(0, Math.min(1, (root.width - 120) / (root.expandedWidth - 120))) : 0
        visible: opacity > 0
        enabled: root.expanded
        Behavior on opacity { NumberAnimation { duration: 100 } }
    }
}
