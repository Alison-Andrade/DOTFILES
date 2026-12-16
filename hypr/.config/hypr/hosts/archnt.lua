-- Laptop (hostname archnt): AMD, tela embutida + o que for conectado.
-- Carregado no fim de hyprland.lua; o que estiver aqui prevalece.

-- A regra vazia aceita eDP-1/eDP-2 e monitores externos sem adivinhar nomes.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

hl.env("XCURSOR_THEME", "Adwaita")

hl.config({
    general = { allow_tearing = false },
    misc = { vrr = 0 },
    input = {
        kb_variant = "",
        kb_model = "abnt2",
        touchpad = {
            natural_scroll = false, -- igual ao PC; true se preferir
            tap_to_click = true,
            disable_while_typing = true,
        },
    },
    xwayland = { force_zero_scaling = true },
})

-- Workspaces 1-8 na tela disponível; sem fixar saídas.
for i = 1, 8 do
    hl.workspace_rule({ workspace = tostring(i), persistent = i <= 2 })
end

-- Opcional: remova os dois hífens para reduzir efeitos e economizar bateria.
-- require("economia")

return {
    autostart = {
        "hypridle",
        "hyprpaper",
        "mako",
        -- Manda o que for copiado aqui para a área de transferência do desktop.
        [[wl-paste --watch sh -c 'ssh -i ~/.ssh/lanmouse -o ConnectTimeout=1 alison@192.168.0.110 "WAYLAND_DISPLAY=wayland-1 wl-copy >/dev/null 2>&1"']],
    },
}
