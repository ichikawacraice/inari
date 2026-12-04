# Avisos do Codex pelos hooks do próprio Codex, com o mesmo `inari-hook`

- **Data:** 2026-12-04
- **Status:** aceito
- **Item:** INA-F41

## Contexto

O operador quer no Inari, com o Codex (`codex-cli` 0.167), as mesmas funções que tem com o Claude Code: pedido de aprovação, "esperando você", fim de turno, sessões. O `notify` do `~/.codex/config.toml` já aponta para outro programa (Codex Computer Use) e não pode ser trocado. Medição (04/12/2026): o Codex tem hooks estáveis no formato do Claude Code (`~/.codex/hooks.json`), com `PermissionRequest` que aceita a mesma resposta `allow`/`deny`; não tem `Notification`, `StopFailure` nem `PostToolBatch`; hook novo só roda depois que o operador confia nele (`/hooks`, por hash da definição); e o processo do Codex herda o ambiente de quem o abriu, inclusive `CLAUDE_CODE_HOST_SESSION_ID`.

## Decisão

- O Inari grava no `~/.codex/hooks.json` (ou `$CODEX_HOME/hooks.json`) uma cópia fixa do `inari-hook`, em `~/Library/Application Support/Inari/hook/`, com o argumento `codex`. A cada abertura, o app atualiza o conteúdo da cópia; o caminho, e com ele o hash da confiança, não muda entre builds. O hook marca o envelope com `produto: codex` e, nesse caso, ignora `CLAUDE_CODE_HOST_SESSION_ID`.
- O envelope sem `produto` continua sendo do Claude: hooks já instalados seguem funcionando.
- O coordenador aplica ao Codex o que falta nele: "esperando você" 60 s depois do `Stop` (cancelado por novo prompt, pedido ou fim de sessão), `Interrupt` fecha os pedidos, `PostToolUse` tira o pedido solto, `SessionEnd` é fim de verdade.
- O cartão mostra o produto, abre `codex://threads/<id>` e lê o título no `session_index.jsonl`.
- O Inari não grava a confiança dos hooks: a tela pede ao operador para confiar em `/hooks`.

## Alternativas consideradas

- **Encadear o `notify`** (o Inari no lugar, chamando o programa anterior): mexe no `config.toml` que o brief protege, só cobre fim de turno e não decide pedidos de aprovação.
- **Ler os rollouts** (`~/.codex/sessions/**/rollout-*.jsonl`): dá fim de turno e pedidos, mas não responde a eles; vira vigia de arquivo com formato não estável.
- **Binário separado `inari-hook-codex`**: mais um executável para assinar e instalar, sem ganho sobre o argumento.
- **Gravar a confiança sozinho** (`hooks.state` no `config.toml`): contorna uma proteção do Codex e mexe no `config.toml`.

## Consequências

- Um passo manual, uma vez só: confiar nos hooks em `/hooks`. Atualizações do Inari não pedem nova confiança (caminho fixo). Build de teste aberto de outra pasta troca o conteúdo da cópia até o Inari da develop abrir de novo.
- No Codex, o hook roda antes do pedido nativo aparecer no terminal: enquanto o cartão está na ilha (até 115 s), o terminal espera. "Abrir no Codex" ou o prazo soltam o hook, e o pedido nativo aparece.
- Sem equivalente no Codex: responder pela ilha a pergunta (o `request_user_input_async` só chega no `PostToolUse`, já aceito; a ilha mostra a pergunta e leva ao app), turno que falhou e sessão sugerida.
- Pedido de aprovação só existe com a sessão pedindo aprovação ("Default permissions" no app, `-a on-request` no terminal); em "Acesso total" nada chega à ilha.
