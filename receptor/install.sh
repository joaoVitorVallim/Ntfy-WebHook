#!/usr/bin/env bash
# Instala o cliente ntfy e os arquivos do autopull nos caminhos finais.
# Uso (de dentro da pasta receptor):  sudo ./install.sh <usuario>
#   ex.: sudo ./install.sh joaovallim
# <usuario> = dono dos repositórios (o mesmo que vai rodar o serviço e o cron).
# Pode ser rodado de novo: não sobrescreve autopull.yml nem autopull.env já existentes.
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "Rode com sudo: sudo ./install.sh <usuario>"; exit 1; }

SRC="$(cd "$(dirname "$0")" && pwd)"
USUARIO="${1:-${SUDO_USER:-}}"
if [ -z "$USUARIO" ] || ! id "$USUARIO" >/dev/null 2>&1; then
  echo "Informe um usuário válido: sudo ./install.sh joaovallim"
  exit 1
fi

copiar_se_nao_existe() { # origem destino permissao
  if [ -e "$2" ]; then
    echo "    mantido (já existe): $2"
  else
    install -m "$3" "$1" "$2"
    echo "    criado: $2"
  fi
}

echo "==> Pacotes básicos"
apt-get update
apt-get install -y git curl jq ca-certificates gnupg libnotify-bin

if ! command -v ntfy >/dev/null 2>&1; then
  echo "==> Instalando cliente ntfy"
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL -o /etc/apt/keyrings/ntfy.gpg https://archive.ntfy.sh/apt/keyring.gpg
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/ntfy.gpg] https://archive.ntfy.sh/apt stable main" \
    > /etc/apt/sources.list.d/ntfy.list
  apt-get update
  apt-get install -y ntfy
else
  echo "==> ntfy já instalado"
fi
# o pacote traz também um servidor ntfy; aqui só usamos o cliente
systemctl disable --now ntfy 2>/dev/null || true

echo "==> Copiando arquivos"
install -m 0755 "$SRC/bin/autopull.sh" "$SRC/bin/ntfy-notify.sh" /usr/local/bin/
mkdir -p /etc/ntfy /etc/autopull
copiar_se_nao_existe "$SRC/etc/ntfy/autopull.yml.example" /etc/ntfy/autopull.yml 0640
copiar_se_nao_existe "$SRC/etc/autopull/autopull.env.example" /etc/autopull/autopull.env 0640
chown root:"$USUARIO" /etc/ntfy/autopull.yml /etc/autopull/autopull.env
chmod 640 /etc/ntfy/autopull.yml /etc/autopull/autopull.env

touch /var/log/autopull.log
chown "$USUARIO": /var/log/autopull.log

sed "s/__USUARIO__/$USUARIO/" "$SRC/systemd/ntfy-autopull.service" > /etc/systemd/system/ntfy-autopull.service
systemctl daemon-reload
systemctl enable ntfy-autopull

if grep -q 'tk_TOKEN_DESTE_PC\|SEU-DOMINIO' /etc/ntfy/autopull.yml; then
  cat <<EOF

Arquivos instalados. O serviço ainda NÃO foi iniciado porque /etc/ntfy/autopull.yml tem valores de exemplo.
Próximos passos (README.md, a partir do passo 3):
  1. Configure a Access key, o alias SSH e clone os repositórios.
  2. sudo nano /etc/ntfy/autopull.yml      (servidor, token e um bloco por repositório)
  3. sudo nano /etc/autopull/autopull.env  (HOST_LABEL e Slack, opcionais)
  4. sudo systemctl restart ntfy-autopull
  5. crontab -e  (linhas do cron/autopull.cron.example)
EOF
else
  systemctl restart ntfy-autopull
  echo
  echo "Serviço reiniciado com a configuração existente:"
  systemctl --no-pager --lines=0 status ntfy-autopull || true
fi
