# autopull-ntfy

Git pull automático nos servidores quando a `main` muda no Bitbucket (push direto ou merge de PR),
usando um servidor **ntfy próprio** exposto pelo **ngrok**.

```
push/merge na main ─► Bitbucket (webhook) ─► ntfy (host_wh) ─► receptores (Eveo, Galeão, ...)
                                                                  └─ autopull.sh: fetch → pull → pós-pull → Slack
```

| Pasta       | Para quê                                                        | Onde rodar |
|-------------|-----------------------------------------------------------------|------------|
| `host_wh/`  | Servidor ntfy + ngrok + usuários/tokens + URL do webhook        | Uma máquina sempre ligada |
| `receptor/` | Cliente ntfy + `autopull.sh` + serviço + cron                   | Cada servidor que dá o git pull |

## Ordem de implantação

1. **host_wh** — siga `host_wh/README.md` até o passo 7 (servidor no ar, webhook criado).
2. **host_wh** — passo 8: gere um token para cada receptor (`new-token.sh eveo`, `new-token.sh galeao`).
3. **receptor** — em cada servidor, siga `receptor/README.md` com o endereço e o token gerados.
4. Faça um commit na `main` e confira o `/var/log/autopull.log` e o Slack.

Uma mesma máquina pode ser host e receptor ao mesmo tempo (o receptor usa `http://localhost:8080`).
