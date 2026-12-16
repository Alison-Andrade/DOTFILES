import QtQuick
import Quickshell.Hyprland

Item {
    id: root

    // Cada entrada contém o item do menu, seu estado e a função para fechá-lo.
    property var menus: []
    property var windows: []
    readonly property bool menuOpen: menus.some(menu => menu.open)

    function containsPosition(item, position) {
        if (!item || !item.visible) return false
        const local = item.mapFromItem(root, position.x, position.y)
        return local.x >= 0 && local.y >= 0
            && local.x < item.width && local.y < item.height
    }

    function closeOutside(position) {
        const entries = root.menus
        for (const menu of entries) {
            if (menu.open && !root.containsPosition(menu.item, position)) menu.close()
        }
    }

    function closeAll() {
        const entries = root.menus
        for (const menu of entries) {
            if (menu.open) menu.close()
        }
    }

    HyprlandFocusGrab {
        windows: root.windows
        active: root.menuOpen
        onCleared: root.closeAll()
    }

    // Observa o clique sem bloquear os botões e campos sob esta área.
    MouseArea {
        anchors.fill: parent
        enabled: root.menuOpen
        acceptedButtons: Qt.AllButtons
        onPressed: mouse => {
            root.closeOutside(Qt.point(mouse.x, mouse.y))
            mouse.accepted = false
        }
    }
}
