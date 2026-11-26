#!/usr/bin/env bash
# Publica uma mensagem de teste num tópico (simula o webhook do Bitbucket).
# Destino na máquina: /opt/ntfy/scripts/publish-test.sh
# Uso: /opt/ntfy/scripts/publish-test.sh <tk_TOKEN_COM_ESCRITA> <topico> [mensagem]
#   ex.: /opt/ntfy/scripts/publish-test.sh tk_AbC123 autopull-teste "teste manual"
# Por padrão usa o endereço público (base-url). Para testar só local: BASE_URL=http://localhost:8080 ...
set -euo pipefail

TOKEN="${1:?uso: publish-test.sh <tk_TOKEN> <topico> [mensagem]}"
TOPICO="${2:?informe o tópico, ex.: autopull-teste}"
MSG="${3:-teste manual}"
NTFY_DIR="${NTFY_DIR:-/opt/ntfy}"

BASE="${BASE_URL:-$(sed -n 's/^base-url: *"\{0,1\}\([^"]*\)"\{0,1\} *$/\1/p' "$NTFY_DIR/server.yml" | head -1)}"

curl -sS -H "Authorization: Bearer $TOKEN" -H "Title: Push" -d "$MSG" "$BASE/$TOPICO"
echo
