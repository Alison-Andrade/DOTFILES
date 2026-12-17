#!/usr/bin/env bash
# Brilho da tela mudado pelo hypridle (laptop). Avisa o Quickshell antes, para o
# OSD de brilho não aparecer; sem o Quickshell rodando, o aviso só falha.
# Uso: idle-brightness.sh dim|restore

qs ipc call brightness quiet >/dev/null 2>&1

case $1 in
    dim) brightnessctl -s set 10% ;;
    restore) brightnessctl -r ;;
    *) echo "uso: $0 dim|restore" >&2; exit 1 ;;
esac
