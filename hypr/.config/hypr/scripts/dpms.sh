#!/usr/bin/env bash
# Liga/desliga todos os monitores (sintaxe Lua do Hyprland 0.55+).
# Uso: dpms.sh on|off
# Sem "monitor" explícito o dispatcher não se comporta de forma confiável,
# por isso aplica monitor a monitor.

action=$1
[[ $action == on || $action == off ]] || { echo "uso: $0 on|off" >&2; exit 1; }

for m in $(hyprctl monitors -j | jq -r '.[].name'); do
    hyprctl dispatch "hl.dsp.dpms({ action = \"$action\", monitor = \"$m\" })" >/dev/null
done
