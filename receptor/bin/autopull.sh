#!/usr/bin/env bash
# Atualiza um repositório quando a branch rastreada (ex.: main) muda no remoto.
# Destino na máquina: /usr/local/bin/autopull.sh
# Uso: autopull.sh <pasta-do-repo> [comando-pos-pull]
#   ex.: autopull.sh /home/joaovallim/workspace/teste
#   ex.: autopull.sh /home/joaovallim/workspace/nappetl "scripts/update.sh"
#
# - Só age se a branch atual (a que está em checkout) tiver commits novos no remoto.
#   Pushes em outras branches geram aviso, mas não fazem nada aqui.
# - O comando pós-pull roda de dentro da pasta do repositório.
# - Configurações opcionais em /etc/autopull/autopull.env (HOST_LABEL, SLACK_WEBHOOK_URL, AUTOPULL_LOG).
set -uo pipefail

REPO="${1:?uso: autopull.sh <pasta-do-repo> [comando-pos-pull]}"
POST_CMD="${2:-}"

ENV_FILE="/etc/autopull/autopull.env"
# shellcheck disable=SC1090
[ -r "$ENV_FILE" ] && . "$ENV_FILE"

LOG="${AUTOPULL_LOG:-/var/log/autopull.log}"
HOST_LABEL="${HOST_LABEL:-$(hostname)}"
SLACK_WEBHOOK_URL="${SLACK_WEBHOOK_URL:-}"
LOCK="/tmp/autopull-$(echo "$REPO" | md5sum | cut -c1-8).lock"

log() { echo "$(date '+%F %T') [$REPO] $*" >> "$LOG"; }

slack() {
  [ -n "$SLACK_WEBHOOK_URL" ] || return 0
  jq -n --arg t "$1" '{text: $t}' \
    | curl -sS -m 10 -X POST -H 'Content-Type: application/json' --data @- "$SLACK_WEBHOOK_URL" >/dev/null \
    || log "AVISO: falha ao enviar para o Slack"
}

# evita duas execuções simultâneas no mesmo repo (aviso do ntfy + cron).
# Espera a outra terminar em vez de desistir: se o cron estava no meio de um fetch quando o
# aviso chegou, esta execução ainda precisa buscar o commit novo.
exec 9>"$LOCK"
flock -w 600 9 || { log "AVISO: outra execução ainda rodando após 10 min; desistindo"; exit 0; }

cd "$REPO" || { log "ERRO: pasta não existe"; exit 1; }
git fetch --quiet 2>>"$LOG" || { log "ERRO: falha no fetch"; exit 1; }

LOCAL=$(git rev-parse HEAD)
REMOTE=$(git rev-parse '@{u}' 2>/dev/null) || { log "ERRO: branch atual sem upstream"; exit 1; }
# nada novo no remoto (igual, ou o local só está à frente): não faz nada
[ "$(git rev-list --count HEAD..@{u})" -eq 0 ] && exit 0

NOME=$(basename "$REPO")
BRANCH=$(git rev-parse --abbrev-ref HEAD)

if ! git pull --ff-only --quiet 2>>"$LOG"; then
  log "ERRO: pull falhou (alteração local?)"
  slack ":x: [$HOST_LABEL] $NOME ($BRANCH): git pull falhou. Verifique alterações locais com git status."
  exit 1
fi

log "atualizado ${LOCAL:0:7} -> ${REMOTE:0:7}"
RESUMO=$(git log -1 --pretty='%an: %s')

if [ -z "$POST_CMD" ]; then
  slack ":arrows_counterclockwise: [$HOST_LABEL] $NOME ($BRANCH) atualizado ${LOCAL:0:7} → ${REMOTE:0:7}"$'\n'"> $RESUMO"
  exit 0
fi

log "pós-pull: $POST_CMD"
if bash -c "$POST_CMD" >> "$LOG" 2>&1; then
  log "pós-pull OK"
  slack ":white_check_mark: [$HOST_LABEL] $NOME ($BRANCH) atualizado ${LOCAL:0:7} → ${REMOTE:0:7} e pós-pull OK"$'\n'"> $RESUMO"
else
  log "ERRO no pós-pull"
  slack ":x: [$HOST_LABEL] $NOME ($BRANCH) atualizado ${LOCAL:0:7} → ${REMOTE:0:7}, mas o pós-pull falhou (\`$POST_CMD\`). Veja $LOG"
  exit 1
fi
