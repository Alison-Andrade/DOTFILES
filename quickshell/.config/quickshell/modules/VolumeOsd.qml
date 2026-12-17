import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Wayland

// Pílula no rodapé da tela que aparece quando o volume ou o mudo do sink padrão
// mudam (teclas de mídia via wpctl, por exemplo) e some sozinha depois de um tempo.
// Não aparece para mudanças feitas pelo módulo de volume da barra.
Scope {
    id: root

    property int timeout: 1500
    property int bottomMargin: 64

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false

    // Só reage depois que o sink se estabiliza, para não aparecer ao iniciar
    // o shell nem ao trocar o dispositivo de saída.
    property bool armed: false
    property bool shown: false
    property bool mapped: false
    property var shownScreen: null

    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }

    onSinkChanged: root.disarm()
    onVolumeChanged: root.show()
    onMutedChanged: root.show()
    Component.onCompleted: root.disarm()

    function disarm() {
        root.armed = false
        armTimer.restart()
    }

    function focusedScreen() {
        const name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
        const screens = Quickshell.screens
        for (let i = 0; i < screens.length; i++) {
            if (screens[i].name === name) return screens[i]
        }
        return screens.length > 0 ? screens[0] : null
    }

    function show() {
        // Mudanças feitas pelo módulo de volume da barra já aparecem nele mesmo.
        if (!root.armed || !root.sink?.ready || VolumeOsdState.changedByBar()) return
        if (!root.shown) root.shownScreen = root.focusedScreen()
        unmapTimer.stop()
        root.mapped = true
        root.shown = true
        hideTimer.restart()
    }

    function iconFor(vol, isMuted) {
        if (isMuted || vol === 0) return ""
        if (vol < 0.25) return ""
        if (vol < 0.6) return ""
        return ""
    }

    Timer {
        id: armTimer
        interval: 800
        onTriggered: root.armed = true
    }

    Timer {
        id: hideTimer
        interval: root.timeout
        onTriggered: {
            root.shown = false
            unmapTimer.restart()
        }
    }

    // Desmapeia a janela só depois da animação de saída terminar.
    Timer {
        id: unmapTimer
        interval: 220
        onTriggered: if (!root.shown) root.mapped = false
    }

    // A janela existe só enquanto aparece (e na animação de saída).
    LazyLoader {
        active: root.mapped

        PanelWindow {
            id: window

            screen: root.shownScreen

            anchors.bottom: true
            margins.bottom: root.bottomMargin
            implicitWidth: pill.width
            implicitHeight: pill.height + 16
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:volumeosd"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            // Máscara vazia: a pílula não captura cliques.
            mask: Region {}

            Rectangle {
                id: pill

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: content.implicitWidth + 36
                height: 40
                radius: height / 2
                color: Theme.backgroundColor
                border.color: "#333338"
                border.width: 1

                opacity: root.shown ? 1 : 0
                Behavior on opacity {
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }

                transform: Translate {
                    y: root.shown ? 0 : 12
                    Behavior on y {
                        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                    }
                }

                Row {
                    id: content

                    anchors.centerIn: parent
                    spacing: 12

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        // Largura fixa para a pílula não "pular" quando o ícone muda.
                        width: iconMetrics.advanceWidth
                        horizontalAlignment: Text.AlignHCenter
                        text: root.iconFor(root.volume, root.muted)
                        color: root.muted ? Theme.dangerColor : Theme.foregroundColor
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize + 2

                        TextMetrics {
                            id: iconMetrics
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize + 2
                            text: ""
                        }
                    }

                    Rectangle {
                        id: track

                        anchors.verticalCenter: parent.verticalCenter
                        width: 160
                        height: 6
                        radius: height / 2
                        color: Theme.hoverColor

                        Rectangle {
                            width: track.width * Math.max(0, Math.min(1, root.volume))
                            height: parent.height
                            radius: height / 2
                            color: Theme.foregroundColor
                            opacity: root.muted ? 0.4 : 1

                            Behavior on width {
                                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: percentMetrics.advanceWidth
                        horizontalAlignment: Text.AlignRight
                        text: Math.round(root.volume * 100) + "%"
                        color: Theme.foregroundColor
                        opacity: root.muted ? 0.5 : 1
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize

                        TextMetrics {
                            id: percentMetrics
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            text: "100%"
                        }
                    }
                }
            }
        }
    }
}
