pragma Singleton

import QtQuick
import Quickshell

// Estado do "manter sistema ativo", compartilhado pelos botões de todos os monitores.
// Guardado entre recargas, para o shell não voltar a deixar o PC dormir sem aviso.
Singleton {
    id: root

    property alias active: persist.active

    function toggle() {
        persist.active = !persist.active
    }

    PersistentProperties {
        id: persist
        reloadableId: "idleInhibitService"
        property bool active: false
    }
}
