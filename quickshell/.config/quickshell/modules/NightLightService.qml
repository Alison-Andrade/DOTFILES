pragma Singleton

import QtQuick
import Quickshell.Io

// Uma única instância atende aos botões de todos os monitores.
Process {
    id: root

    // Temperatura em kelvin, aplicada na próxima ativação.
    property int temperature: 4000
    readonly property bool active: running
    property bool stopping: false
    property string error: ""

    command: ["hyprsunset", "--temperature", root.temperature.toString()]

    function toggle() {
        if (stopping) return

        if (running) {
            stopping = true
            // SIGTERM encerra somente o processo iniciado por este módulo.
            running = false
        } else {
            error = ""
            running = true
        }
    }

    stdout: SplitParser {
        onRead: data => console.log("[hyprsunset] " + data)
    }

    stderr: SplitParser {
        onRead: data => console.warn("[hyprsunset] " + data)
    }

    onExited: (exitCode, exitStatus) => {
        if (!root.stopping) {
            root.error = "Não foi possível manter o hyprsunset ativo"
            console.warn(root.error + " (código " + exitCode + ", estado " + exitStatus + ")")
        }
        root.stopping = false
    }
}
