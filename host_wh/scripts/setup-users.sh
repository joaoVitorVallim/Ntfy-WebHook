#!/usr/bin/env bash
# Cria os usuários e permissões do ntfy e gera o token do webhook do Bitbucket.
# Destino na máquina: /opt/ntfy/scripts/setup-users.sh
# Uso: /opt/ntfy/scripts/setup-users.sh [usuario-admin]     (padrão: admin)
#
#   bitbucket -> publica nos tópicos autopull-*   (webhook)
#   autopull  -> lê os tópicos autopull-*         (PCs receptores; um token por PC)
#   <admin>   -> administrador (ver tudo pela interface web)
#
# Rodar de novo é seguro para usuários e permissões, mas gera um NOVO token do Bitbucket.
set -euo pipefail

NTFY_DIR="${NTFY_DIR:-/opt/ntfy}"
ADMIN="${1:-admin}"
PREFIXO="${TOPIC_PREFIX:-autopull-}"
cd "$NTFY_DIR"

nt()   { docker compose exec ntfy ntfy "$@"; }      # interativo (pede senha)
nt_t() { docker compose exec -T ntfy ntfy "$@"; }   # sem terminal (para capturar saída)

existe() { nt_t user list 2>&1 | grep -q "user $1 ("; }

criar() { # usuario [admin]
  if existe "$1"; then
    echo "==> usuário $1 já existe"
    return
  fi
  echo "==> criando usuário $1 (digite uma senha)"
  if [ "${2:-}" = admin ]; then
    nt user add --role=admin "$1" || echo "    (não criado; talvez já exista)"
  else
    nt user add "$1" || echo "    (não criado; talvez já exista)"
  fi
}

criar bitbucket
criar autopull
criar "$ADMIN" admin

echo "==> permissões"
nt_t access bitbucket "${PREFIXO}*" write-only
nt_t access autopull  "${PREFIXO}*" read-only

echo "==> token do Bitbucket"
TOKEN=$(nt_t token add --label=bitbucket bitbucket | grep -o 'tk_[A-Za-z0-9]*')
echo "TOKEN_BITBUCKET=$TOKEN"
echo "(guarde num gerenciador de senhas)"
echo
"$NTFY_DIR/scripts/gen-auth.sh" "$TOKEN"
