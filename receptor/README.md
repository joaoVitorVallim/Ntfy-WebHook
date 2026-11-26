# receptor — PC que recebe o aviso e dá o git pull

Esta pasta configura um **PC receptor** (ex.: Eveo, Galeão). Ele mantém uma conexão de saída com o
servidor ntfy (pasta `host_wh/`) e, a cada aviso num tópico assinado, roda o `autopull.sh`:
`git fetch` → compara → `git pull --ff-only` → comando pós-pull (opcional) → aviso no Slack (opcional).

```
push/merge na main ─► Bitbucket ─► servidor ntfy ─► ESTE PC: serviço ntfy-autopull
                                                        │
                    command: autopull.sh <repo> ["scripts/update.sh"]
                             └─ fetch → compara → pull → pós-pull → Slack
```

- **Sem porta aberta**: o PC só faz conexões de saída.
- **Seguro**: o aviso só diz "olhe o repositório"; quem decide é o `git fetch` autenticado.
- **Só a branch em checkout**: pushes em outras branches chegam, mas não fazem nada.
- **Reserva**: um cron a cada 10 minutos roda o mesmo script, caso algum aviso se perca.

---

## Onde cada arquivo vai parar

| Arquivo nesta pasta                   | Destino na máquina                              | Quem coloca lá |
|---------------------------------------|-------------------------------------------------|----------------|
| `bin/autopull.sh`                     | `/usr/local/bin/autopull.sh`                    | `install.sh`   |
| `bin/ntfy-notify.sh`                  | `/usr/local/bin/ntfy-notify.sh`                 | `install.sh`   |
| `etc/ntfy/autopull.yml.example`       | `/etc/ntfy/autopull.yml` (root:usuario, 640)    | `install.sh` (só se não existir) |
| `etc/autopull/autopull.env.example`   | `/etc/autopull/autopull.env` (root:usuario, 640)| `install.sh` (só se não existir) |
| `systemd/ntfy-autopull.service`       | `/etc/systemd/system/ntfy-autopull.service`     | `install.sh` (troca `__USUARIO__`) |
| `ssh/config.example`                  | **acrescentar** em `~/.ssh/config`              | você (passo 3) |
| `cron/autopull.cron.example`          | `crontab -e` do usuário                         | você (passo 6) |
| `install.sh`                          | (roda daqui mesmo, não é copiado)               | você           |

> **Atenção:** a configuração do cliente fica em **`/etc/ntfy/`**. `/opt/ntfy/` é a pasta do
> **servidor** (só existe na máquina do `host_wh`). Se o arquivo for parar em `/opt/ntfy`, o
> serviço falha com `open /etc/ntfy/autopull.yml: no such file or directory`.

## Antes de começar, peça ao administrador do servidor

Saída do `new-token.sh` no servidor (um token por PC):

| Valor           | Exemplo                                     |
|-----------------|---------------------------------------------|
| `default-host`  | `https://quiet-river-5821.ngrok-free.app`   |
| `default-token` | `tk_XyZ789...`                              |
| tópico(s)       | `autopull-nappetl`, `autopull-teste`        |

Se este PC for a **mesma máquina** do servidor, use `http://localhost:8080` como `default-host`.

---

## Passo 1 — Trazer esta pasta para a máquina

```bash
git clone <seu-repositorio> ~/infra        # ou copie só a pasta receptor
cd ~/infra/autopull-ntfy/receptor
```

## Passo 2 — Instalar (cliente ntfy, scripts e serviço)

```bash
sudo ./install.sh joaovallim       # o usuário dono dos repositórios
```

O instalador:

- instala `git curl jq libnotify-bin` e o cliente `ntfy` (e **desliga** o servidor ntfy que vem no pacote);
- copia os scripts para `/usr/local/bin/` e os exemplos para `/etc/ntfy/` e `/etc/autopull/`;
- cria o serviço `ntfy-autopull` (habilitado, mas só inicia depois que você preencher o `autopull.yml`).

<details>
<summary>Instalação manual (equivalente ao install.sh)</summary>

```bash
sudo apt update && sudo apt install -y git curl jq ca-certificates gnupg libnotify-bin

sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL -o /etc/apt/keyrings/ntfy.gpg https://archive.ntfy.sh/apt/keyring.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/ntfy.gpg] https://archive.ntfy.sh/apt stable main" \
  | sudo tee /etc/apt/sources.list.d/ntfy.list
sudo apt update && sudo apt install -y ntfy
sudo systemctl disable --now ntfy

sudo install -m 0755 bin/autopull.sh bin/ntfy-notify.sh /usr/local/bin/
sudo mkdir -p /etc/ntfy /etc/autopull
sudo cp etc/ntfy/autopull.yml.example /etc/ntfy/autopull.yml
sudo cp etc/autopull/autopull.env.example /etc/autopull/autopull.env
sudo chown root:$USER /etc/ntfy/autopull.yml /etc/autopull/autopull.env
sudo chmod 640 /etc/ntfy/autopull.yml /etc/autopull/autopull.env
sudo touch /var/log/autopull.log && sudo chown $USER: /var/log/autopull.log
sed "s/__USUARIO__/$USER/" systemd/ntfy-autopull.service | sudo tee /etc/systemd/system/ntfy-autopull.service >/dev/null
sudo systemctl daemon-reload && sudo systemctl enable ntfy-autopull
```
</details>

## Passo 3 — Acesso ao repositório (Access key + alias SSH)

Rode **sem sudo**, com o seu usuário. Um par de chaves por repositório e por PC.

```bash
ssh-keygen -t ed25519 -f ~/.ssh/bb_nappetl -N ""
cat ~/.ssh/bb_nappetl.pub
```

Cadastre a saída em **Bitbucket → repositório → Repository settings → Access keys → Add key**
(somente leitura, vale só para aquele repositório).

Acrescente o alias no **final** do `~/.ssh/config` (modelo em `ssh/config.example`) e ajuste a permissão:

```bash
cat >> ~/.ssh/config << 'EOF'

Host bb-nappetl
    HostName bitbucket.org
    User git
    IdentityFile ~/.ssh/bb_nappetl
    IdentitiesOnly yes
EOF
chmod 600 ~/.ssh/config
```

Teste (responda **yes** na primeira vez — obrigatório, senão o serviço trava esperando essa resposta)
e clone **usando o alias**, na branch `main`:

```bash
ssh -T git@bb-nappetl
git clone -b main git@bb-nappetl:WORKSPACE/nappetl.git ~/workspace/nappetl
```

Repositório já clonado com outro remote? Ajuste:

```bash
git -C ~/workspace/nappetl remote set-url origin git@bb-nappetl:WORKSPACE/nappetl.git
```

> Use sempre o alias no lugar de `bitbucket.org`. Se o `~/.ssh/config` já tem um bloco
> `Host bitbucket.org` com outra chave, um clone com `git@bitbucket.org:...` usa essa chave e
> pode falhar com "repository does not exist".

## Passo 4 — Configurar o que este PC escuta e executa

```bash
sudo nano /etc/ntfy/autopull.yml
```

```yaml
default-host: https://quiet-river-5821.ngrok-free.app
default-token: tk_TOKEN_DESTE_PC

subscribe:
  # git pull + scripts/update.sh (build da imagem)
  - topic: autopull-nappetl
    command: '/usr/local/bin/autopull.sh /home/joaovallim/workspace/nappetl "scripts/update.sh"'

  # git pull + pop-up na área de trabalho (só faz sentido em PC com interface gráfica)
  - topic: autopull-teste
    command: '/usr/local/bin/ntfy-notify.sh; /usr/local/bin/autopull.sh /home/joaovallim/workspace/teste'
```

| Quero...                            | command |
|-------------------------------------|---------|
| só git pull                         | `'/usr/local/bin/autopull.sh /caminho/repo'` |
| git pull + comando depois           | `'/usr/local/bin/autopull.sh /caminho/repo "scripts/update.sh"'` |
| pop-up + git pull                   | `'/usr/local/bin/ntfy-notify.sh; /usr/local/bin/autopull.sh /caminho/repo'` |
| só pop-up (testar comunicação)      | `/usr/local/bin/ntfy-notify.sh` |

- O comando pós-pull roda **de dentro da pasta do repositório** e **só quando houve atualização**.
  Ex.: no Eveo, `"scripts/update.sh && <comando que carrega a imagem no cluster>"`; no Galeão, só `"scripts/update.sh"`.
- Se o `update.sh` também faz `git pull --rebase`, tudo bem: o repositório já estará atualizado e ele não faz nada.
- Use caminhos absolutos (`/home/joaovallim/...`, não `~`).

Slack e nome do servidor (opcional):

```bash
sudo nano /etc/autopull/autopull.env
```

```bash
HOST_LABEL="Eveo"
SLACK_WEBHOOK_URL="https://hooks.slack.com/services/XXX/YYY/ZZZ"
AUTOPULL_LOG="/var/log/autopull.log"
```

O Slack recebe: ✅ atualizado + pós-pull OK, 🔄 atualizado (sem pós-pull) ou ❌ falha no pull/pós-pull.

## Passo 5 — Testar e iniciar

Teste o script manualmente (faça antes um commit na `main` pelo Bitbucket):

```bash
/usr/local/bin/autopull.sh /home/joaovallim/workspace/nappetl "scripts/update.sh"
tail /var/log/autopull.log          # "atualizado xxxxxxx -> yyyyyyy"
```

Teste o cliente em primeiro plano (Ctrl+C para sair) e depois inicie o serviço:

```bash
ntfy subscribe --config /etc/ntfy/autopull.yml --from-config
sudo systemctl restart ntfy-autopull
systemctl status ntfy-autopull --no-pager      # active (running)
```

## Passo 6 — Polling de segurança (cron)

```bash
crontab -e        # com o seu usuário, sem sudo
```

Uma linha por repositório, com os **mesmos argumentos** do `autopull.yml` (modelo em `cron/autopull.cron.example`):

```
*/10 * * * * /usr/local/bin/autopull.sh /home/joaovallim/workspace/nappetl "scripts/update.sh"
```

Se o repositório já tinha uma linha antiga no cron (ex.: o `update.sh` do NappETL rodando sozinho), **remova-a**:
agora quem chama o `update.sh` é o `autopull.sh`, e só quando há mudança.

## Passo 7 — Teste final

1. Reinicie o PC.
2. Faça um commit (ou merge de PR) na `main`.
3. Em segundos: `tail /var/log/autopull.log` mostra a atualização, e o Slack recebe o aviso.

---

## Operação do dia a dia

| Tarefa                    | Comando / ação |
|---------------------------|----------------|
| Adicionar repositório     | Passo 3 (chave, alias, clone) → bloco no `/etc/ntfy/autopull.yml` → linha no cron → `sudo systemctl restart ntfy-autopull` |
| Aplicar mudanças no yml   | `sudo systemctl restart ntfy-autopull` |
| Ver atualizações          | `tail -f /var/log/autopull.log` |
| Logs do serviço           | `journalctl -u ntfy-autopull -n 30 --no-pager` |
| Ler mensagens do tópico   | `curl -H "Authorization: Bearer tk_TOKEN_DESTE_PC" "https://SEU-DOMINIO/autopull-nappetl/json?poll=1&since=all"` |
| Testar a chave SSH        | `ssh -T git@bb-nappetl` |
| Atualizar os scripts      | `git pull` no repositório de infra e `sudo ./install.sh <usuario>` de novo (não sobrescreve suas configs) |

## Solução de problemas

| Sintoma | Causa provável / solução |
|---------|--------------------------|
| `Unit ntfy-autopull.service not found` | Serviço não criado nesta máquina: rode o `install.sh`. |
| `open /etc/ntfy/autopull.yml: no such file or directory` | Arquivo no lugar errado (ex.: `/opt/ntfy`). `sudo mv /opt/ntfy/autopull.yml /etc/ntfy/` e ajuste dono/permissão (passo 2). |
| `changed on disk. Run 'systemctl daemon-reload'` | `sudo systemctl daemon-reload && sudo systemctl restart ntfy-autopull` |
| Serviço reinicia em loop (401/403) | Token inválido, removido ou sem leitura no tópico. Peça um novo (`new-token.sh`). |
| `Could not resolve hostname bb-...` | Alias ausente/errado no `~/.ssh/config`; rode `chmod 600 ~/.ssh/config`. |
| `repository does not exist or you do not have access` | Clone com `bitbucket.org` em vez do alias, ou chave pública não cadastrada nas Access keys. |
| `could not create work tree dir: Permission denied` | Destino do root. Clone no seu home ou `sudo mkdir -p <pasta> && sudo chown $USER <pasta>`. |
| Log: `ERRO: pull falhou (alteração local?)` | Alguém editou arquivos no PC: `git status` na pasta, descarte ou commite. |
| Log: `ERRO: branch atual sem upstream` | `git -C <pasta> branch --set-upstream-to=origin/main` |
| Pop-up não aparece | `User=` do serviço deve ser o usuário logado na área de trabalho; teste `NTFY_MESSAGE=oi /usr/local/bin/ntfy-notify.sh`. |
| `[1]+ Stopped journalctl ...` | Foi um Ctrl+Z. Use `--no-pager`; encerre com `kill %1`. |

## Remover tudo deste PC

```bash
sudo systemctl disable --now ntfy-autopull
sudo rm -f /etc/systemd/system/ntfy-autopull.service && sudo systemctl daemon-reload
sudo apt purge -y ntfy
sudo rm -rf /etc/ntfy /etc/autopull /etc/apt/sources.list.d/ntfy.list /etc/apt/keyrings/ntfy.gpg
sudo rm -f /usr/local/bin/autopull.sh /usr/local/bin/ntfy-notify.sh /var/log/autopull.log /tmp/autopull-*.lock
crontab -l | grep -v autopull | crontab -
# chaves SSH do autopull: rm ~/.ssh/bb_<repo>* e apague o bloco "Host bb-<repo>" do ~/.ssh/config
```
