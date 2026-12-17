pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Uma única instância atende aos módulos de rede de todos os monitores. Lê IPs, DNS e
// VPNs com network_status.py; Wi-Fi e cabo vêm do Quickshell.Networking, no módulo.
Singleton {
    id: root

    readonly property string script: Quickshell.shellPath("modules/network_status.py")

    property var primary: null
    property var vpns: []
    property var tailscale: null
    property var warp: null
    property bool loaded: false

    property string pendingAction: ""
    property string error: ""
    property string copied: ""

    // Menus abertos: com algum aberto, a lista de dispositivos do Tailscale
    // e os estados das VPNs são atualizados com mais frequência.
    property int watchers: 0

    readonly property bool tailscaleUp: tailscale?.state === "Running"
    // A VPN só conta se o tráfego de internet passa por ela: o Tailscale sozinho
    // conecta os dispositivos, mas só desvia a internet com um exit node.
    readonly property bool vpnActive: (warp?.status === "Connected")
        || vpns.some(v => v.active)
        || (tailscaleUp && tailscale.exitNode !== null)

    function watch(open) {
        root.watchers = Math.max(0, root.watchers + (open ? 1 : -1))
        if (open) root.refresh()
    }

    function refresh() {
        if (statusProc.running) statusProc.again = true
        else statusProc.running = true
    }

    function run(args) {
        if (actionProc.running) return
        root.error = ""
        root.pendingAction = args.join(" ")
        actionProc.command = ["python3", root.script].concat(args)
        actionProc.running = true
    }

    function copy(text) {
        if (!text) return
        Quickshell.execDetached(["wl-copy", "--", text])
        root.copied = text
        copiedTimer.restart()
    }

    function openUrl(url) {
        Quickshell.execDetached(["xdg-open", url])
    }

    function readStatus(text) {
        try {
            const status = JSON.parse(text)
            root.primary = status.primary
            root.vpns = status.vpns
            root.tailscale = status.tailscale
            root.warp = status.warp
            root.loaded = true
        } catch (_) {
            if (text.trim()) console.warn("[network] resposta inesperada: " + text.trim())
        }
    }

    function readAction(text) {
        try {
            const result = JSON.parse(text)
            if (!result.ok) root.error = result.error || "Não foi possível concluir a ação."
        } catch (_) {
            root.error = "Não foi possível concluir a ação."
        }
        root.pendingAction = ""
        root.refresh()
    }

    Component.onCompleted: root.refresh()

    Process {
        id: statusProc
        property bool again: false
        command: ["python3", root.script, "status"]
        stdout: StdioCollector { onStreamFinished: root.readStatus(text) }
        stderr: StdioCollector { onStreamFinished: if (text.trim()) console.warn("[network] " + text.trim()) }
        onExited: {
            if (again) {
                again = false
                running = true
            }
        }
    }

    Process {
        id: actionProc
        stdout: StdioCollector { onStreamFinished: root.readAction(text) }
        stderr: StdioCollector { }
    }

    // Eventos do NetworkManager (cabo, Wi-Fi, VPN, conectividade) disparam uma leitura.
    Process {
        id: monitorProc
        running: true
        command: ["nmcli", "monitor"]
        stdout: SplitParser { onRead: debounce.restart() }
        onExited: monitorRestart.start()
    }

    Timer {
        id: monitorRestart
        interval: 5000
        onTriggered: monitorProc.running = true
    }

    Timer {
        id: debounce
        interval: 400
        onTriggered: root.refresh()
    }

    Timer {
        running: true
        repeat: true
        // Menu fechado: o "nmcli monitor" já avisa das mudanças do NetworkManager; o
        // timer só cobre o que ele não vê (Tailscale, portal cativo).
        interval: root.watchers > 0 ? 4000 : 120000
        onTriggered: root.refresh()
    }

    Timer {
        id: copiedTimer
        interval: 1500
        onTriggered: root.copied = ""
    }
}
