import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import "." as Modules

FocusScope {
    id: root

    property int padding: 12
    property int expandedWidth: 340
    property bool expanded: false
    property bool controlsExpanded: false
    clip: true

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property var outputNodes: Pipewire.nodes.values.filter(node => node.audio && node.isSink && !node.isStream)
    // Áudio que cada aplicativo está tocando (streams de reprodução).
    // (para o Quickshell, um stream que toca é "sink": recebe o áudio do app; os de gravação não são)
    readonly property var appStreams: Pipewire.nodes.values.filter(node => node.audio && node.isStream && node.isSink)
    // O speech-dispatcher deixa um stream mudo sempre aberto: fica fora do mixer.
    readonly property var mixerStreams: appStreams.filter(node => !node.name.startsWith("speech-dispatcher"))
    readonly property bool hovering: headerArea.containsMouse || sliderArea.containsMouse || sliderArea.pressed
    readonly property bool showControls: expanded || controlsExpanded
    readonly property real targetWidth: expanded ? expandedWidth : layout.implicitWidth + padding * 2
    readonly property real targetHeight: expanded ? menu.y + menu.implicitHeight + 12 : 28

    implicitWidth: targetWidth
    implicitHeight: targetHeight

    Behavior on implicitWidth {
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }
    Behavior on implicitHeight {
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }

    onExpandedChanged: {
        if (expanded) root.forceActiveFocus()
    }
    Keys.onEscapePressed: root.expanded = false

    onHoveringChanged: {
        if (hovering) {
            collapseTimer.stop()
            root.controlsExpanded = true
        } else {
            collapseTimer.start()
        }
    }

    Timer {
        id: collapseTimer
        interval: 200
        onTriggered: root.controlsExpanded = false
    }

    PwObjectTracker {
        objects: (root.sink ? root.outputNodes.concat([root.sink]) : root.outputNodes).concat(root.appStreams)
    }

    function deviceName(node) {
        return node ? (node.description || node.nickname || node.name || "Saída de áudio") : "Sem saída de áudio"
    }

    function selectOutput(node) {
        if (!node?.ready || !root.outputNodes.includes(node) || node === root.sink) return
        Pipewire.preferredDefaultAudioSink = node
    }

    function setVolume(value) {
        if (root.sink?.ready && root.sink?.audio) {
            VolumeOsdState.markBarChange()
            root.sink.audio.volume = Math.max(0, Math.min(1, value))
        }
    }

    function toggleMute() {
        if (root.sink?.ready && root.sink?.audio) {
            VolumeOsdState.markBarChange()
            root.sink.audio.muted = !root.sink.audio.muted
        }
    }

    function streamName(node) {
        const props = node?.properties ?? {}
        return props["application.name"] || node?.description || node?.name || "Aplicativo"
    }

    // O que está tocando (título da aba, música…), quando o app informa.
    function streamDetails(node) {
        const media = node?.properties?.["media.name"] ?? ""
        return media === "playback" ? "" : media
    }

    function streamIcon(node) {
        const props = node?.properties ?? {}
        const names = [props["application.icon-name"], props["application.id"],
                       props["application.process.binary"], node?.name?.toLowerCase()]
        for (const name of names) {
            if (!name) continue
            const path = Quickshell.iconPath(name, true)
            if (path) return path
            const entry = DesktopEntries.heuristicLookup(name)
            const entryPath = entry?.icon ? Quickshell.iconPath(entry.icon, true) : ""
            if (entryPath) return entryPath
        }
        return ""
    }

    function setStreamVolume(node, value) {
        if (node?.ready && node.audio) node.audio.volume = Math.max(0, Math.min(1, value))
    }

    function toggleStreamMute(node) {
        if (node?.ready && node.audio) node.audio.muted = !node.audio.muted
    }

    function openMixer() {
        Quickshell.execDetached(["pavucontrol"])
        root.expanded = false
    }

    function iconFor(vol, isMuted) {
        if (isMuted || vol === 0) return ""
        if (vol < 0.25) return ""
        if (vol < 0.6) return ""
        return ""
    }

    Item {
        width: parent.width
        height: 28

        MouseArea {
            id: headerArea
            objectName: "volumeIconArea"
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor

            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) root.toggleMute()
                else root.expanded = !root.expanded
            }
            onWheel: (wheel) => {
                if (wheel.angleDelta.y !== 0)
                    root.setVolume(root.volume + (wheel.angleDelta.y > 0 ? 0.02 : -0.02))
            }
        }

        Text {
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            opacity: root.expanded ? Math.max(0, Math.min(1, (root.width - 240) / (root.expandedWidth - 240))) : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 100 } }
            text: "Volume"
            color: Theme.foregroundColor
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            font.bold: true
        }

        RowLayout {
            id: layout
            anchors.right: parent.right
            anchors.rightMargin: root.padding
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            Item {
                visible: Layout.preferredWidth > 0
                Layout.preferredHeight: 28
                Layout.preferredWidth: root.showControls ? 80 : 0
                clip: true

                Behavior on Layout.preferredWidth {
                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                }

                Rectangle {
                    id: track
                    width: 80
                    height: 6
                    anchors.verticalCenter: parent.verticalCenter
                    radius: height / 2
                    color: Theme.hoverColor

                    Rectangle {
                        width: track.width * Math.max(0, Math.min(1, root.volume))
                        height: parent.height
                        radius: height / 2
                        color: Theme.foregroundColor
                        opacity: root.muted ? 0.4 : 1
                    }
                }

                MouseArea {
                    id: sliderArea
                    objectName: "volumeSliderArea"
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor

                    onPressed: (mouse) => root.setVolume(mouse.x / track.width)
                    onPositionChanged: (mouse) => {
                        if (pressed) root.setVolume(mouse.x / track.width)
                    }
                    onWheel: (wheel) => {
                        if (wheel.angleDelta.y !== 0)
                            root.setVolume(root.volume + (wheel.angleDelta.y > 0 ? 0.02 : -0.02))
                    }
                }
            }

            Item {
                visible: Layout.preferredWidth > 0
                Layout.preferredWidth: root.showControls ? percentText.implicitWidth : 0
                Layout.preferredHeight: percentText.implicitHeight
                clip: true

                Behavior on Layout.preferredWidth {
                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                }

                Text {
                    id: percentText
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.muted ? "0%" : Math.round(root.volume * 100) + "%"
                    color: Theme.foregroundColor
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }
            }

            Text {
                text: root.iconFor(root.volume, root.muted)
                color: Theme.foregroundColor
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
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

        sourceComponent: Modules.VolumeMenu {
            controller: root
        }
    }
}
