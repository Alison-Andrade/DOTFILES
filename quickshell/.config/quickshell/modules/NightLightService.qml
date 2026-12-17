pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Uma única instância atende aos botões de todos os monitores. O hyprsunset roda
// desacoplado do Quickshell, então continua ativo quando a configuração recarrega;
// o estado vem do pgrep ao carregar e depois de cada troca.
Singleton {
    id: root

    // Temperatura em kelvin, aplicada na próxima ativação.
    property int temperature: 4000
    property bool active: false
    // Entre a troca e a confirmação pelo pgrep.
    property bool busy: false
    property string error: ""
    property bool expected: false

    function toggle() {
        if (busy) return

        busy = true
        error = ""
        expected = !active
        if (expected) {
            Quickshell.execDetached(["hyprsunset", "--temperature", temperature.toString()])
        } else {
            // Só um hyprsunset consegue controlar a cor da tela; desligar é parar qualquer um.
            Quickshell.execDetached(["pkill", "-x", "hyprsunset"])
        }
        active = expected
        checkTimer.restart()
    }

    Timer {
        id: checkTimer
        interval: 1000
        onTriggered: check.running = true
    }

    Process {
        id: check
        running: true
        command: ["pgrep", "-x", "hyprsunset"]
        onExited: exitCode => {
            const running = exitCode === 0
            if (root.busy && running !== root.expected) {
                root.error = root.expected ? "Não foi possível ativar o hyprsunset"
                                           : "Não foi possível parar o hyprsunset"
                console.warn(root.error)
            }
            root.active = running
            root.busy = false
        }
    }
}
