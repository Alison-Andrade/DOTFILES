pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland

// Ajudantes de monitor usados pelas janelas que aparecem só na tela em foco.
Singleton {
    // ShellScreen do monitor em foco no Hyprland (ou o primeiro, se não achar).
    function focusedScreen() {
        const name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
        const screens = Quickshell.screens
        for (let i = 0; i < screens.length; i++) {
            if (screens[i].name === name) return screens[i]
        }
        return screens.length > 0 ? screens[0] : null
    }
}
