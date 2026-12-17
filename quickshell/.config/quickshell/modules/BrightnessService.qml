pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Brilho da tela interna (notebook). As teclas continuam chamando o brightnessctl
// pelo Hyprland; aqui só se acompanha o valor pelo sysfs, que o kernel avisa a
// cada mudança. Sem backlight (desktop), available fica falso e nada aparece.
Singleton {
    id: root

    // O mesmo expoente dos binds (brightnessctl -e4): o valor mostrado segue
    // os passos das teclas, não o valor bruto.
    property real exponent: 4
    property string sysfsDir: "/sys/class/backlight"
    // Escolhido pelo brightnessctl, para ser o mesmo dispositivo que as teclas mudam.
    property string device: ""

    property int raw: -1
    property int max: 0
    readonly property bool available: device !== "" && max > 0 && raw >= 0
    readonly property real value: available ? Math.pow(Math.min(raw, max) / max, 1 / exponent) : 0

    // Só para mudanças depois da primeira leitura.
    signal adjusted()

    Process {
        running: true
        command: ["brightnessctl", "-m", "-c", "backlight", "info"]
        stdout: StdioCollector {
            // Ex.: intel_backlight,backlight,12000,50%,24000
            onStreamFinished: {
                const fields = text.trim().split("\n")[0].split(",")
                if (fields.length >= 5 && fields[1] === "backlight") root.device = fields[0]
            }
        }
    }

    FileView {
        path: root.device ? root.sysfsDir + "/" + root.device + "/max_brightness" : ""
        onLoaded: root.max = parseInt(text()) || 0
    }

    FileView {
        path: root.device ? root.sysfsDir + "/" + root.device + "/actual_brightness" : ""
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const next = parseInt(text())
            if (isNaN(next) || next === root.raw) return
            const first = root.raw < 0
            root.raw = next
            if (!first) root.adjusted()
        }
    }
}
