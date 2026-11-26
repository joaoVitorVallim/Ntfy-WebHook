# host_wh — Servidor ntfy (recebe o webhook e distribui os avisos)

Esta pasta configura a máquina que hospeda o **servidor ntfy**: o ponto central que recebe o
webhook do Bitbucket e entrega o aviso aos PCs receptores (pasta `receptor/`).

```
Bitbucket (push na main / merge de PR) ──HTTPS──► ngrok ──túnel──► ESTA MÁQUINA: ntfy (Docker, 127.0.0.1:8080)
                                                                        │
PCs receptores (Eveo, Galeão, ...) ──HTTPS──► ngrok ──túnel────────────┘  (cada PC com token de leitura)
```

- **Servidor fechado** (`deny-all`): sem token ninguém lê nem publica.
- **Papéis separados**: `bitbucket` só publica; `autopull` só lê; um token por PC, revogável.
- **Sem porta aberta**: o ntfy só escuta em `127.0.0.1`; o acesso externo é só pelo ngrok.

> **Esta máquina precisa ficar ligada o tempo todo.** Se desligar, os PCs não recebem avisos
> (o cron de segurança dos receptores continua atualizando a cada 10 minutos).

---

## Onde cada arquivo vai parar

| Arquivo nesta pasta        | Destino na máquina                   | Quem coloca lá |
|----------------------------|--------------------------------------|----------------|
| `docker-compose.yml`       | `/opt/ntfy/docker-compose.yml`       | `install.sh`   |
| `server.yml.example`       | `/opt/ntfy/server.yml`               | `install.sh` (só se não existir) |
| `ngrok.yml.example`        | `/etc/ngrok/ngrok.yml` (perm. 600)   | `install.sh` (só se não existir) |
| `scripts/setup-users.sh`   | `/opt/ntfy/scripts/setup-users.sh`   | `install.sh`   |
| `scripts/gen-auth.sh`      | `/opt/ntfy/scripts/gen-auth.sh`      | `install.sh`   |
| `scripts/new-token.sh`     | `/opt/ntfy/scripts/new-token.sh`     | `install.sh`   |
| `scripts/publish-test.sh`  | `/opt/ntfy/scripts/publish-test.sh`  | `install.sh`   |
| `install.sh`               | (roda daqui mesmo, não é copiado)    | você           |

Pastas criadas pelo Docker em `/opt/ntfy`: `cache/` (mensagens das últimas 12h) e `lib/` (**usuários e tokens — faça backup**).

## Valores que você vai preencher

| Marcador                  | O que é                                           | Exemplo                            |
|---------------------------|---------------------------------------------------|------------------------------------|
| `SEU-DOMINIO`             | Domínio **fixo** do ngrok (painel > Domains)      | `quiet-river-5821.ngrok-free.app`  |
| `COLE_AQUI_SEU_AUTHTOKEN` | Authtoken da conta ngrok (painel > Your Authtoken)| `2abC...xyz`                       |
| `TOKEN_BITBUCKET`         | Token do usuário que publica (gerado no passo 6)  | `tk_AbC123...`                     |
| `AUTH`                    | Token do Bitbucket codificado para a URL          | `QmVhcmVyIHRr...`                  |
| tópico                    | Um por repositório: `autopull-<repo>`             | `autopull-nappetl`                 |

## Requisitos

- Ubuntu ou Linux Mint com internet e um usuário com `sudo`.
- Conta gratuita em [ngrok.com](https://ngrok.com).
- Permissão de administrador nos repositórios do Bitbucket (para criar o webhook).

---

## Passo 1 — Trazer esta pasta para a máquina

```bash
git clone <seu-repositorio> ~/infra        # ou copie só a pasta host_wh
cd ~/infra/autopull-ntfy/host_wh
```

## Passo 2 — Instalar (Docker, ngrok e arquivos)

```bash
sudo ./install.sh
```

Depois **saia da sessão e entre de novo** (ou `sudo reboot`). Fechar e abrir o terminal não basta:
o grupo `docker` só vale numa sessão nova. Para testar sem reiniciar: `newgrp docker`.

```bash
docker run --rm hello-world      # deve imprimir "Hello from Docker!"
```

<details>
<summary>Instalação manual (equivalente ao install.sh)</summary>

```bash
sudo apt update && sudo apt install -y ca-certificates curl gnupg

# Docker (repositório oficial; usa a base Ubuntu também no Linux Mint)
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] \
https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}") stable" \
  | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo systemctl enable --now docker
sudo usermod -aG docker $USER

# ngrok
curl -sSL https://ngrok-agent.s3.amazonaws.com/ngrok.asc | sudo tee /etc/apt/trusted.gpg.d/ngrok.asc >/dev/null
echo "deb https://ngrok-agent.s3.amazonaws.com bookworm main" | sudo tee /etc/apt/sources.list.d/ngrok.list
sudo apt update && sudo apt install -y ngrok

# arquivos
sudo mkdir -p /opt/ntfy/scripts /etc/ngrok
sudo cp docker-compose.yml /opt/ntfy/
sudo cp server.yml.example /opt/ntfy/server.yml
sudo cp scripts/*.sh /opt/ntfy/scripts/ && sudo chmod +x /opt/ntfy/scripts/*.sh
sudo cp ngrok.yml.example /etc/ngrok/ngrok.yml && sudo chmod 600 /etc/ngrok/ngrok.yml
sudo chown -R $USER: /opt/ntfy
```
</details>

## Passo 3 — Domínio fixo do ngrok e configuração

1. Em [dashboard.ngrok.com](https://dashboard.ngrok.com), copie o **Authtoken** e, em **Domains**,
   o seu domínio gratuito (se a lista estiver vazia, clique em **New Domain**).
   O formato correto é `palavra-palavra-1234.ngrok-free.app`. Um endereço com código + IP
   (`a1b2-203-0-113-10.ngrok-free.app`) é temporário e muda a cada reinício: não use.
2. Edite os dois arquivos trocando `SEU-DOMINIO` (e o authtoken):

```bash
nano /opt/ntfy/server.yml          # base-url: "https://SEU-DOMINIO.ngrok-free.app"
sudo nano /etc/ngrok/ngrok.yml     # authtoken e url
```

## Passo 4 — Subir o ntfy

```bash
cd /opt/ntfy
docker compose up -d
curl http://localhost:8080/v1/health       # {"healthy":true}
```

## Passo 5 — Publicar com o ngrok (serviço)

Teste em primeiro plano (Ctrl+C para sair):

```bash
sudo ngrok start --config /etc/ngrok/ngrok.yml ntfy
# em outro terminal:
curl https://SEU-DOMINIO.ngrok-free.app/v1/health    # {"healthy":true}
```

Instale como serviço para subir junto com a máquina:

```bash
sudo ngrok service install --config /etc/ngrok/ngrok.yml
sudo ngrok service start
curl https://SEU-DOMINIO.ngrok-free.app/v1/health
```

## Passo 6 — Usuários, permissões e token do Bitbucket

```bash
/opt/ntfy/scripts/setup-users.sh joao      # "joao" = seu usuário admin para a interface web
```

O script pede uma senha para cada usuário e no final imprime:

- `TOKEN_BITBUCKET=tk_...` → guarde num gerenciador de senhas;
- `AUTH=...` e a **URL do webhook** pronta.

Testes de permissão:

```bash
curl -d "teste" https://SEU-DOMINIO.ngrok-free.app/autopull-teste                # 403 (recusado)
/opt/ntfy/scripts/publish-test.sh tk_TOKEN_BITBUCKET autopull-teste              # JSON com "id"
```

> Rodar o `setup-users.sh` de novo gera **outro** token do Bitbucket. Para só gerar a URL de
> outro repositório, use o `gen-auth.sh` (passo 7).

## Passo 7 — Webhook no Bitbucket (um por repositório)

Gere a URL com o tópico do repositório:

```bash
/opt/ntfy/scripts/gen-auth.sh tk_TOKEN_BITBUCKET autopull-nappetl
```

No repositório: **Repository settings → Webhooks → Add webhook**

| Campo    | Valor                                         |
|----------|-----------------------------------------------|
| Title    | `autopull`                                    |
| URL      | a URL impressa pelo `gen-auth.sh`             |
| Status   | Active                                        |
| Triggers | **Repository push** (padrão)                  |

- Um merge de PR na `main` também gera um evento de push, então **só o trigger de push** cobre
  os dois casos (push direto e merge de PR) com um único aviso.
- Pushes em outras branches também disparam o aviso, mas os receptores só atualizam se a branch
  em checkout (a `main`) mudou.
- A URL dá permissão de publicar: trate como senha.

Teste: faça um commit pelo Bitbucket e veja em **View requests** do webhook — deve haver uma requisição com código **200**.

## Passo 8 — Token para cada PC receptor

```bash
/opt/ntfy/scripts/new-token.sh eveo
/opt/ntfy/scripts/new-token.sh galeao
```

O script imprime o `default-host` e o `default-token` para entregar a quem for configurar o PC
(guia `receptor/README.md`). O nome (`eveo`) é só um rótulo livre para identificar o token depois.

> Se um receptor for **esta mesma máquina**, ele pode usar `http://localhost:8080` como
> `default-host`: funciona igual e não consome a cota do ngrok.

## Passo 9 — Ver as mensagens no navegador (opcional)

1. Abra `https://SEU-DOMINIO.ngrok-free.app`. Na página de aviso do ngrok, clique em **Visit Site**.
2. **Sign in** com o usuário admin do passo 6.
3. **Subscribe to topic** → `autopull-nappetl`.

Sem login o navegador não mostra nada: é o `deny-all` funcionando.

---

## Operação do dia a dia

Rode os comandos de dentro de `/opt/ntfy`.

| Tarefa                        | Comando / ação |
|-------------------------------|----------------|
| Novo repositório              | `scripts/gen-auth.sh tk_TOKEN_BITBUCKET autopull-<repo>` e criar o webhook (passo 7) |
| Novo PC receptor              | `scripts/new-token.sh <nome>` |
| Desativar um PC               | `docker compose exec ntfy ntfy token list autopull` e `docker compose exec ntfy ntfy token remove autopull tk_...` |
| Nova aplicação que publica    | `docker compose exec ntfy ntfy user add app-x` · `... ntfy access app-x "topico" write-only` · `... ntfy token add app-x` |
| Usuários e permissões         | `docker compose exec ntfy ntfy user list` |
| Logs do ntfy / ngrok          | `docker compose logs -f ntfy` · `sudo journalctl -u ngrok -f` |
| Atualizar o ntfy              | `docker compose pull && docker compose up -d` |
| Backup                        | copiar `/opt/ntfy` (usuários e tokens em `lib/user.db`) |

## Limites

- **ngrok gratuito, por mês:** 20.000 requisições HTTP, 1 GB de tráfego, até 3 endpoints e 1 domínio.
  Sobra para poucos PCs e repositórios. Se crescer, use plano pago do ngrok ou Cloudflare Tunnel com domínio próprio.
- **ntfy (padrões ajustáveis no `server.yml`):** 30 assinaturas simultâneas por IP, mensagem de até 4 KB,
  cache de 12h.

## Solução de problemas

| Sintoma | Causa provável / solução |
|---------|--------------------------|
| `permission denied ... docker.sock` | Falta sair e entrar na sessão depois do `install.sh` (ou `newgrp docker`). Confira com `groups`. |
| `/v1/health` ok no localhost, falha no domínio | ngrok parado ou config errada: `sudo journalctl -u ngrok -n 50`; confira `url:` e `upstream: 8080` em `/etc/ngrok/ngrok.yml`. |
| URL do ngrok mudou | Foi usado o endereço temporário. Use o domínio fixo do painel no `ngrok.yml` e no `base-url`. |
| `user ... does not exist` | Crie o usuário antes (`setup-users.sh`). |
| Webhook com 401/403 | `AUTH` errado, token removido ou falta `write-only` para `bitbucket`. Gere de novo com `gen-auth.sh`. |
| Webhook com 400 | Problema no template: teste a URL só com `?auth=...`. |
| Navegador não mostra mensagens | Faça login (passo 9). |

## Remover tudo desta máquina

```bash
cd /opt/ntfy && docker compose down -v; cd ~
sudo rm -rf /opt/ntfy
sudo ngrok service stop; sudo ngrok service uninstall
sudo apt purge -y ngrok && sudo rm -rf /etc/ngrok /etc/apt/sources.list.d/ngrok.list /etc/apt/trusted.gpg.d/ngrok.asc
# Docker só se não for usado por mais nada (confira antes com: docker ps -a)
```
