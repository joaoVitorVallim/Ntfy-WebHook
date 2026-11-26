#!/usr/bin/env bash
# Instala Docker + ngrok e copia os arquivos do servidor ntfy para os caminhos finais.
# Uso (de dentro da pasta host_wh):  sudo ./install.sh
# Pode ser rodado de novo: não sobrescreve server.yml nem ngrok.yml já existentes.
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "Rode com sudo: sudo ./install.sh"; exit 1; }

SRC="$(cd "$(dirname "$0")" && pwd)"
DONO="${SUDO_USER:-root}"
NTFY_DIR=/opt/ntfy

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
apt-get install -y ca-certificates curl gnupg

if ! command -v docker >/dev/null 2>&1; then
  echo "==> Instalando Docker (repositório oficial; funciona em Ubuntu e Linux Mint)"
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc
  CODENAME=$(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $CODENAME stable" \
    > /etc/apt/sources.list.d/docker.list
  apt-get update
  apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
else
  echo "==> Docker já instalado"
fi
systemctl enable --now docker
if [ "$DONO" != root ]; then
  usermod -aG docker "$DONO"
fi

if ! command -v ngrok >/dev/null 2>&1; then
  echo "==> Instalando ngrok"
  curl -sSL https://ngrok-agent.s3.amazonaws.com/ngrok.asc -o /etc/apt/trusted.gpg.d/ngrok.asc
  echo "deb https://ngrok-agent.s3.amazonaws.com bookworm main" > /etc/apt/sources.list.d/ngrok.list
  apt-get update
  apt-get install -y ngrok
else
  echo "==> ngrok já instalado"
fi

echo "==> Copiando arquivos"
mkdir -p "$NTFY_DIR/scripts" /etc/ngrok
install -m 0644 "$SRC/docker-compose.yml" "$NTFY_DIR/docker-compose.yml"
copiar_se_nao_existe "$SRC/server.yml.example" "$NTFY_DIR/server.yml" 0644
copiar_se_nao_existe "$SRC/ngrok.yml.example" /etc/ngrok/ngrok.yml 0600
install -m 0755 "$SRC"/scripts/*.sh "$NTFY_DIR/scripts/"
chown -R "$DONO": "$NTFY_DIR"

cat <<EOF

Instalação concluída. Próximos passos (README.md, a partir do passo 3):
  1. Saia da sessão e entre de novo (ou reinicie) para usar o Docker sem sudo.
  2. Edite /opt/ntfy/server.yml        (base-url com o domínio do ngrok)
  3. Edite sudo nano /etc/ngrok/ngrok.yml (authtoken e url)
  4. cd /opt/ntfy && docker compose up -d
  5. sudo ngrok service install --config /etc/ngrok/ngrok.yml && sudo ngrok service start
  6. /opt/ntfy/scripts/setup-users.sh
EOF
