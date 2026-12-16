pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// Seletor de projeção no estilo Super+P do Windows: tela do computador,
// duplicar, estender ou somente a segunda tela. A lógica fica em display_mode.py.
Scope {
    id: root

    property bool open: false
    property int selected: 0
    property bool userMoved: false
    // Verdadeiro quando a seleção mudou com Super+P: soltar o Super aplica a escolha.
    property bool cycled: false
    property var shownScreen: null

    property string currentMode: "internal"
    property string primaryName: ""
    property var externals: []
    readonly property bool hasExternal: externals.length > 0

    readonly property var modes: [
        { id: "internal", title: "Somente tela\ndo computador", left: "1", right: "" },
        { id: "duplicate", title: "Duplicar", left: "1", right: "1" },
        { id: "extend", title: "Estender", left: "1", right: "2" },
        { id: "external", title: "Somente segunda\ntela", left: "", right: "1" }
    ]

    readonly property string script: Quickshell.shellPath("modules/display_mode.py")

    function available(index) {
        return index === 0 || root.hasExternal
    }

    function modeIndex(mode) {
        for (let i = 0; i < modes.length; i++) {
            if (modes[i].id === mode) return i
        }
        return 0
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
        root.shownScreen = root.focusedScreen()
        root.userMoved = false
        root.cycled = false
        root.selected = root.modeIndex(root.currentMode)
        root.open = true
        root.refresh()
    }

    function close() {
        root.open = false
    }

    function move(step) {
        root.userMoved = true
        if (!root.hasExternal) {
            root.selected = 0
            return
        }
        root.selected = (root.selected + step + modes.length) % modes.length
    }

    function apply(index) {
        if (!root.available(index) || applyProc.running) return
        const mode = modes[index].id
        root.close()
        if (mode === root.currentMode) return
        applyProc.command = ["python3", root.script, "apply", mode]
        applyProc.running = true
    }

    function refresh() {
        if (!statusProc.running) statusProc.running = true
    }

    function readStatus(text) {
        try {
            const status = JSON.parse(text)
            root.currentMode = status.mode
            root.primaryName = status.primary || ""
            root.externals = status.externals
            if (root.open && !root.userMoved) root.selected = root.modeIndex(status.mode)
        } catch (error) {
            console.warn("[display_mode] resposta inesperada: " + text)
        }
    }

    function reportError(text) {
        const message = text.trim() || "Não foi possível alterar o modo de projeção."
        console.warn("[display_mode] " + message)
        notifyProc.command = ["notify-send", "-a", "Quickshell", "Projeção", message]
        notifyProc.running = true
    }

    Component.onCompleted: root.refresh()

    GlobalShortcut {
        name: "toggleDisplayMode"
        description: "Escolhe como usar a tela externa ou projetor"
        // Como no Windows, repetir o atalho com o Super pressionado percorre as opções.
        onPressed: {
            if (root.open) {
                root.move(1)
                root.cycled = true
            } else {
                root.show()
            }
        }
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name === "monitorremoved") {
                // Se o projetor sair no modo "somente segunda tela", religa a tela principal.
                if (!recoverProc.running) recoverProc.running = true
            } else if (event.name === "monitoradded") {
                root.refresh()
            }
        }
    }

    Process {
        id: statusProc
        command: ["python3", root.script, "status"]
        stdout: StdioCollector { onStreamFinished: root.readStatus(text) }
        stderr: StdioCollector { onStreamFinished: if (text.trim()) console.warn("[display_mode] " + text.trim()) }
    }

    Process {
        id: applyProc
        stdout: StdioCollector { onStreamFinished: if (text.trim()) root.readStatus(text) }
        stderr: StdioCollector { onStreamFinished: if (text.trim()) root.reportError(text) }
    }

    Process {
        id: recoverProc
        command: ["python3", root.script, "recover"]
        stdout: StdioCollector { onStreamFinished: if (text.trim()) root.readStatus(text) }
        stderr: StdioCollector { onStreamFinished: if (text.trim()) root.reportError(text) }
    }

    Process { id: notifyProc }

    // Duas telas desenhadas: a acesa mostra o número que aparece nela.
    component ScreenGlyph: Rectangle {
        property string label: ""
        readonly property bool lit: label !== ""

        width: 40
        height: 26
        radius: 3
        color: lit ? Theme.accentColor : "transparent"
        border.width: lit ? 0 : 1
        border.color: Qt.rgba(1, 1, 1, 0.35)

        Text {
            anchors.centerIn: parent
            text: parent.label
            color: Theme.foregroundColor
            font.family: Theme.fontFamily
            font.pixelSize: 13
            font.bold: true
        }
    }

    LazyLoader {
        active: root.open

        PanelWindow {
            id: window

            screen: root.shownScreen
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            color: Qt.rgba(0, 0, 0, 0.45)
            exclusionMode: ExclusionMode.Ignore

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:displaymode"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            // Clicar fora do cartão fecha sem mudar nada.
            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
            }

            Rectangle {
                id: card

                anchors.centerIn: parent
                width: content.implicitWidth + 40
                height: content.implicitHeight + 36
                radius: 8
                color: Theme.backgroundColor
                border.color: "#333338"
                border.width: 1
                focus: true

                NumberAnimation on opacity { from: 0; to: 1; duration: 120 }

                Keys.onPressed: event => {
                    switch (event.key) {
                    case Qt.Key_Escape:
                        root.close()
                        break
                    case Qt.Key_Left:
                    case Qt.Key_Up:
                    case Qt.Key_Backtab:
                        root.move(-1)
                        break
                    case Qt.Key_Right:
                    case Qt.Key_Down:
                    case Qt.Key_Tab:
                        root.move(1)
                        break
                    case Qt.Key_Return:
                    case Qt.Key_Enter:
                    case Qt.Key_Space:
                        root.apply(root.selected)
                        break
                    case Qt.Key_1:
                    case Qt.Key_2:
                    case Qt.Key_3:
                    case Qt.Key_4:
                        root.apply(event.key - Qt.Key_1)
                        break
                    default:
                        return
                    }
                    event.accepted = true
                }

                // Soltar o Super depois de percorrer as opções aplica a escolha e fecha,
                // como no Alt+Tab. Com um único Super+P o seletor fica aberto para
                // setas, mouse ou Enter.
                Keys.onReleased: event => {
                    const isSuper = event.key === Qt.Key_Super_L || event.key === Qt.Key_Super_R
                        || event.key === Qt.Key_Meta
                    if (isSuper && root.cycled && !event.isAutoRepeat) {
                        root.apply(root.selected)
                        event.accepted = true
                    }
                }

                // Impede que cliques no cartão cheguem à área que fecha o menu.
                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    id: content

                    anchors.centerIn: parent
                    spacing: 14

                    Text {
                        text: "Projetar"
                        color: Theme.foregroundColor
                        font.family: Theme.fontFamily
                        font.pixelSize: 16
                        font.bold: true
                    }

                    Text {
                        text: root.hasExternal
                            ? root.primaryName + "  +  " + root.externals.join(", ")
                            : "Nenhuma tela externa detectada"
                        color: root.hasExternal ? Qt.rgba(1, 1, 1, 0.6) : Theme.dangerColor
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                    }

                    Row {
                        spacing: 8

                        Repeater {
                            model: root.modes

                            Rectangle {
                                id: tile

                                required property var modelData
                                required property int index
                                readonly property bool enabledMode: root.available(index)
                                readonly property bool isSelected: root.selected === index
                                readonly property bool isCurrent: root.currentMode === modelData.id

                                width: 140
                                height: 116
                                radius: 6
                                opacity: enabledMode ? 1 : 0.35
                                color: isSelected ? Theme.hoverColor : "transparent"
                                border.width: isCurrent ? 2 : (isSelected ? 1 : 0)
                                border.color: isCurrent ? Theme.accentColor : Qt.rgba(1, 1, 1, 0.25)

                                Accessible.role: Accessible.Button
                                Accessible.name: modelData.title.replace("\n", " ")
                                Accessible.onPressAction: root.apply(index)

                                Behavior on color { ColorAnimation { duration: 120 } }

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 12

                                    Row {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        spacing: 6

                                        ScreenGlyph { label: tile.modelData.left }
                                        ScreenGlyph { label: tile.modelData.right }
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        // Altura de duas linhas para alinhar os ícones de todas as opções.
                                        height: 34
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        text: tile.modelData.title
                                        color: Theme.foregroundColor
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: tile.enabledMode
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        root.userMoved = true
                                        root.selected = tile.index
                                    }
                                    onClicked: root.apply(tile.index)
                                }
                            }
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "Segure Super e aperte P para escolher  ·  ← → Enter  ·  Esc fecha"
                        color: Qt.rgba(1, 1, 1, 0.45)
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }
                }
            }
        }
    }
}
