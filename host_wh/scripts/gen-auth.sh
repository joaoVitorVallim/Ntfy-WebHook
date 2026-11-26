#!/usr/bin/env bash
# Gera o parâmetro auth= e a URL pronta do webhook do Bitbucket.
# Destino na máquina: /opt/ntfy/scripts/gen-auth.sh
# Uso: /opt/ntfy/scripts/gen-auth.sh <tk_TOKEN_BITBUCKET> [topico]
#   ex.: /opt/ntfy/scripts/gen-auth.sh tk_AbC123 autopull-nappetl
set -euo pipefail

TOKEN="${1:?uso: gen-auth.sh <tk_TOKEN_BITBUCKET> [topico]}"
TOPICO="${2:-autopull-NOME-DO-REPO}"
NTFY_DIR="${NTFY_DIR:-/opt/ntfy}"

BASE="${BASE_URL:-$(sed -n 's/^base-url: *"\{0,1\}\([^"]*\)"\{0,1\} *$/\1/p' "$NTFY_DIR/server.yml" | head -1)}"
AUTH=$(printf 'Bearer %s' "$TOKEN" | base64 -w0 | tr -d '=')

echo "AUTH=$AUTH"
echo
echo "URL do webhook (Bitbucket > Repository settings > Webhooks > Add webhook):"
echo "${BASE}/${TOPICO}?auth=${AUTH}&tpl=1&t=Push&m=%7B%7B.repository.full_name%7D%7D"
echo
echo "A URL dá permissão de publicar: trate como senha."
