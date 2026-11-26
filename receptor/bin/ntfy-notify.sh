#!/usr/bin/env bash
# Mostra um pop-up na área de trabalho com o título e a mensagem recebidos do ntfy.
# Destino na máquina: /usr/local/bin/ntfy-notify.sh
# O serviço roda fora da sessão gráfica; o DBUS_SESSION_BUS_ADDRESS aponta para a sessão do usuário.
# Em máquinas sem área de trabalho (servidores), simplesmente não faz nada.
DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u)/bus"
export DBUS_SESSION_BUS_ADDRESS
command -v notify-send >/dev/null 2>&1 || exit 0
notify-send "${NTFY_TITLE:-ntfy}" "${NTFY_MESSAGE:-}" 2>/dev/null || true
