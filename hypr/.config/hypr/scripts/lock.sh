#!/usr/bin/env bash
# lock_cmd do hypridle: abre o hyprlock, recuperando de um hyprlock travado.
#
# O estado "sessão bloqueada" é mantido pelo hypridle via on_lock_cmd/on_unlock_cmd
# (eventos reais do compositor), no arquivo $STATE. Se existe um hyprlock rodando
# mas a sessão NÃO está bloqueada, esse hyprlock está travado: mata e abre outro.

STATE="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/hypr-session-locked"
GRACE=15   # segundos: um hyprlock mais novo que isso pode estar só iniciando

pid=$(pgrep -xo hyprlock)

if [[ -n $pid ]]; then
    # Sessão realmente bloqueada -> nada a fazer
    [[ -e $STATE ]] && exit 0

    # Recém-iniciado, ainda pode estar adquirindo o lock -> não mexe
    age=$(ps -o etimes= -p "$pid" | tr -d ' ')
    (( ${age:-0} < GRACE )) && exit 0

    # Travado: rodando há tempo sem segurar o lock
    logger -t hypr-lock "hyprlock travado (pid $pid, ${age}s, sessão desbloqueada) — reiniciando"
    pkill -x hyprlock
    for _ in {1..20}; do pgrep -x hyprlock >/dev/null || break; sleep 0.1; done
    pkill -9 -x hyprlock
fi

exec hyprlock
