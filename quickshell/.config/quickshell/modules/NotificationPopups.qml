pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "." as Modules

// Popups de notificação no canto superior direito do monitor em foco, logo abaixo da barra.
// Com o mouse em cima, o popup não some; clicar executa a ação padrão.
Scope {
    id: root

    property int popupWidth: 380
    property int topMargin: 40
    property int rightMargin: 8

    readonly property bool active: NotificationService.popups.length > 0
    property bool mapped: false
    property var shownScreen: null

    onActiveChanged: {
        if (active) {
            unmapTimer.stop()
            root.shownScreen = root.focusedScreen()
            root.mapped = true
        } else {
            unmapTimer.restart()
        }
    }

    function focusedScreen() {
        const name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
        const screens = Quickshell.screens
        for (let i = 0; i < screens.length; i++) {
            if (screens[i].name === name) return screens[i]
        }
        return screens.length > 0 ? screens[0] : null
    }

    // Desmapeia a janela só depois da animação de saída do último popup.
    Timer {
        id: unmapTimer
        interval: 220
        onTriggered: if (!root.active) root.mapped = false
    }

    // A janela existe só enquanto aparece (e na animação de saída).
    LazyLoader {
        active: root.mapped

        PanelWindow {
            id: window

            screen: root.shownScreen

            anchors.top: true
            anchors.right: true
            margins.top: root.topMargin
            margins.right: root.rightMargin
            implicitWidth: root.popupWidth
            implicitHeight: Math.max(1, list.contentHeight)
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:notifications"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            // Só os cards capturam cliques.
            mask: Region { item: list }

            ListView {
                id: list

                width: parent.width
                height: contentHeight
                interactive: false
                spacing: 8

                model: ScriptModel {
                    values: NotificationService.popups
                }

                delegate: Modules.NotificationCard {
                    id: card

                    required property var modelData
                    readonly property int timeout: NotificationService.popupTimeout(modelData)

                    notification: modelData
                    popup: true
                    width: list.width

                    onActivated: NotificationService.hidePopup(card.modelData)

                    Timer {
                        id: hideTimer
                        interval: card.timeout
                        running: card.timeout > 0 && !card.hovered
                        onTriggered: NotificationService.hidePopup(card.modelData)
                    }

                    // Conteúdo atualizado pelo app (mesmo id): o popup ganha tempo de novo.
                    Connections {
                        target: card.modelData
                        function onSummaryChanged() { hideTimer.restart() }
                        function onBodyChanged() { hideTimer.restart() }
                    }
                }

                add: Transition {
                    NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 180; easing.type: Easing.OutCubic }
                    NumberAnimation { property: "x"; from: 40; to: 0; duration: 180; easing.type: Easing.OutCubic }
                }
                // A janela nasce junto com o primeiro popup: para a lista ele é carga inicial, não um add.
                populate: Transition {
                    NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 180; easing.type: Easing.OutCubic }
                    NumberAnimation { property: "x"; from: 40; to: 0; duration: 180; easing.type: Easing.OutCubic }
                }
                remove: Transition {
                    NumberAnimation { property: "opacity"; to: 0; duration: 150 }
                    NumberAnimation { property: "x"; to: 40; duration: 150; easing.type: Easing.InCubic }
                }
                displaced: Transition {
                    NumberAnimation { property: "y"; duration: 180; easing.type: Easing.OutCubic }
                }
            }
        }
    }
}
