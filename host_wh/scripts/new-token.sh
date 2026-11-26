#!/usr/bin/env bash
# Cria um token de leitura para um PC receptor.
# Destino na máquina: /opt/ntfy/scripts/new-token.sh
# Uso: /opt/ntfy/scripts/new-token.sh <nome-do-pc> [usuario]     (usuario padrão: autopull)
#   ex.: /opt/ntfy/scripts/new-token.sh eveo
# O nome é só um rótulo para você identificar o token depois (não precisa ser o hostname).
set -euo pipefail

LABEL="${1:?uso: new-token.sh <nome-do-pc> [usuario]}"
USUARIO="${2:-autopull}"
NTFY_DIR="${NTFY_DIR:-/opt/ntfy}"
cd "$NTFY_DIR"

BASE=$(sed -n 's/^base-url: *"\{0,1\}\([^"]*\)"\{0,1\} *$/\1/p' server.yml | head -1)
TOKEN=$(docker compose exec -T ntfy ntfy token add --label="$LABEL" "$USUARIO" | grep -o 'tk_[A-Za-z0-9]*')

cat <<EOF
Entregue a quem for configurar o PC "$LABEL":
  default-host:  $BASE
  default-token: $TOKEN

Para revogar depois:
  docker compose exec ntfy ntfy token list $USUARIO
  docker compose exec ntfy ntfy token remove $USUARIO $TOKEN
EOF
