-- Desktop (hostname archlinux): NVIDIA, DP-1 180 Hz + HDMI-A-1 120 Hz.
-- Carregado no fim de hyprland.lua; o que estiver aqui prevalece.

local mainMod = "SUPER"

hl.monitor({ output = "DP-1", mode = "1920x1080@180", position = "0x0", scale = 1, vrr = 2 })
hl.monitor({ output = "HDMI-A-1", mode = "1920x1080@120", position = "1920x0", scale = 1, vrr = 0 })

hl.env("WLR_NO_HARDWARE_CURSORS", "1")
hl.env("LIBVA_DRIVER_NAME", "nvidia")
hl.env("GBM_BACKEND", "nvidia-drm")
hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
hl.env("__GL_YIELD", "USLEEP")
hl.env("NVD_BACKEND", "direct")

hl.config({
    general = { allow_tearing = true },
})

hl.device({
    name = "epic-mouse-v1",
    sensitivity = -0.5,
})

hl.device({
    name = "opentabletdriver-virtual-keyboard",
    kb_layout = "us",
    kb_variant = "",
    kb_options = "",
})

hl.bind(mainMod .. " + SHIFT + Y", hl.dsp.exec_cmd("killall waybar && waybar &"))

-- DP-1 -> Workspaces 1-4
hl.workspace_rule({ workspace = "1", monitor = "DP-1", persistent = true, default = true })
hl.workspace_rule({ workspace = "2", monitor = "DP-1", persistent = true })
hl.workspace_rule({ workspace = "3", monitor = "DP-1" })
hl.workspace_rule({ workspace = "4", monitor = "DP-1" })

-- HDMI-A-1 -> Workspaces 5-8
hl.workspace_rule({ workspace = "5", monitor = "HDMI-A-1", default = true })
hl.workspace_rule({ workspace = "6", monitor = "HDMI-A-1" })
hl.workspace_rule({ workspace = "7", monitor = "HDMI-A-1" })
hl.workspace_rule({ workspace = "8", monitor = "HDMI-A-1" })

-- hypridle e hyprpaper rodam como serviços do systemd --user nesta máquina.
return {
    autostart = {
        "/usr/bin/steam %U -nochatui -nofriendsui -silent",
    },
}
