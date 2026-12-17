import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import "." as Modules

Rectangle {
    id: root

    radius: 4
    property int padding: 4
    color: Theme.backgroundColor

    implicitWidth: layout.implicitWidth + padding * 2
    implicitHeight: layout.implicitHeight + padding * 2

    readonly property bool menuOpen: menuLoader.item?.opened ?? false
    readonly property var menuWindow: menuLoader.item
    property bool menuRequested: false

    // Ícones que já têm módulo próprio na barra. O blueman-tray só mostra o ícone;
    // o blueman-applet (agente de pareamento) continua rodando.
    property var hiddenIds: ["blueman"]

    function closeMenu() {
        menuLoader.item?.close()
    }

    function openMenu(anchor, handle) {
        root.menuRequested = true
        const menu = menuLoader.item
        menu.anchorItem = anchor
        menu.menu = handle
        menu.open()
    }

    // A janela do menu existe só aberta e durante a animação de fechar.
    LazyLoader {
        id: menuLoader
        active: root.menuRequested

        Modules.TrayMenu {
            // Descarrega depois, fora do sinal da própria janela que vai ser destruída.
            onVisibleChanged: if (!visible) Qt.callLater(() => {
                if (!(menuLoader.item?.visible ?? false)) root.menuRequested = false
            })
        }
    }

    RowLayout {
        id: layout
        anchors.centerIn: parent
        spacing: 6

        Repeater {
            model: SystemTray.items.values.filter(item => !root.hiddenIds.includes(item.id))

            delegate: Item {
                id: trayIcon
                required property SystemTrayItem modelData

                implicitWidth: 20
                implicitHeight: 20

                Image {
                    anchors.fill: parent
                    anchors.margins: 2
                    source: trayIcon.modelData.icon
                    sourceSize: Qt.size(16, 16)
                }

                MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

                onClicked: (mouse) => {
                    if (mouse.button === Qt.LeftButton) {
                        if (trayIcon.modelData.onlyMenu) {
                            root.openMenu(trayIcon, trayIcon.modelData.menu)
                        } else {
                            trayIcon.modelData.activate()
                        }
                    } else if (mouse.button === Qt.RightButton) {
                        root.openMenu(trayIcon, trayIcon.modelData.menu)
                    } else if (mouse.button === Qt.MiddleButton) {
                        trayIcon.modelData.secondaryActivate()
                    }
                }
            }
            }
        }
    }
}

