# Contratos do Inari

Descreve o que o código faz hoje. Fontes: `EventoDeHook.swift`, `Decisao.swift`, `Socket.swift`, `Coordenador.swift`, `InstaladorDeHooks.swift`, `ModeloDeCartao.swift`, `Interacao.swift`, `CaixaDeCartoes.swift`, `VigiaDePasta.swift`.

## Eventos de hook e o que cada um vira

O Claude Code chama o `inari-hook` com o JSON do evento no stdin. O hook só lê os campos `hook_event_name`, `session_id`, `cwd`, `transcript_path`, `permission_mode`, `agent_id`, `tool_name`, `tool_input`, `tool_response`, `notification_type`, `message`, `reason`, `source`, `last_assistant_message`, `error`, `error_details`, `permission_suggestions`, `tool_use_id` e `is_interrupt`; o resto é ignorado.

Eventos que **esperam resposta** (o Claude Code fica parado até o hook responder):

| Evento | Quando | Vira |
|---|---|---|
| `PermissionRequest` (qualquer ferramenta, menos `AskUserQuestion`) | permissão pedida | cartão "permissão": Permitir, Negar, Sempre permitir (quando há regra, ver abaixo), Abrir no Claude |
| `PreToolUse` com `tool_name = AskUserQuestion` | pergunta ao operador | cartão "pergunta": Responder, Abrir no Claude |

O `PermissionRequest` de `AskUserQuestion` **não decide e não espera**: a pergunta vai pelo `PreToolUse`. Um "permitir" no `PermissionRequest` liberaria a ferramenta sem resposta.

**Sempre permitir (INA-F48).** Fonte: `RegraDeSempre.swift`; decisão em `docs/adr/2026-12-04-sempre-permitir-pelas-regras-locais.md`. O botão aparece só no cartão normal (não na linha compacta) de um `PermissionRequest` do **Claude** ainda esperando, quando `regraParaSempre` acha regra:

- `Bash`: as entradas `addRules` + `allow` de `permission_suggestions` (o que o próprio Claude Code gravaria). Sem botão se não há nenhuma ou se alguma regra não é `Bash` com conteúdo. A regra vem **com aviso** (texto em laranja, sem confirmação extra) quando ela ou o comando cru (trecho por trecho, separado por `&&`, `||`, `;`, `|`, `&`) começa por comando destrutivo, de rede, de elevação ou interpretador (`rm`, `mv`, `cp`, `sudo`, `curl`, `ssh`, `bash`, `python3`, `npx`, `docker`…), tem `` ` ``, `$(` ou `>` para arquivo, ou é `git`/`gh`/`npm` fora dos subcomandos seguros (`git status|diff|log|show|add|commit|fetch|…`, `gh pr|run|issue|repo view|list|diff|checks|status|watch`, `npm test|run <script>|lint|build|typecheck`).
- `Edit`/`Write`/`MultiEdit`/`NotebookEdit` (regra `Edit`) e `Read` (regra `Read`): o Inari monta `/<pasta do arquivo relativa ao cwd>/**`, ou `/<arquivo>` na raiz. Sem botão fora do `cwd` (symlink resolvido, sem diferenciar maiúsculas), com curinga (`* ? [ ] { } \`) no caminho, ou em `.claude`, `.git`, `.gitconfig`, `.gitmodules`, `.mcp.json`, `.husky`, `.vscode`, `.env*`.
- Ferramenta MCP (`mcp__…`): regra da ferramenta inteira, sem `ruleContent`, com aviso. Exceção: `…__start_session` fica sem botão (o cartão "Sessão sugerida" depende desse pedido). `WebFetch`: `domain:<host da url>`, com aviso.
- `WebSearch`, `Skill`, `Task` e outras, e o Codex: sem botão. Com aviso, o botão continua: quem decide é o operador (INA-F48). O Codex reserva `updatedPermissions` e falha fechado.

A linha acima dos botões diz o que será gravado: `Sempre permitir grava Bash(swift test *) em .claude/settings.local.json — vale no projeto inteiro, em todos os worktrees`. Quem grava é o Claude Code (destino `localSettings`); numa sessão em worktree, o arquivo é o do checkout principal (medido no 2.1.335), e a regra vale nos outros worktrees.

Eventos que **não esperam** (o hook sai logo, sem escrever nada):

| Evento | Efeito no app |
|---|---|
| `Stop` | não cria cartão (o cartão a cada fim de turno incomodava; pedido do operador em 03/12/2026); fecha, sem decisão, permissão e pergunta abertas da sessão (o turno acabou) |
| `Notification` com `notification_type = idle_prompt` | cria a "sessão parada" (cartão "Esperando você", com o resumo da última fala do Claude); substitui a anterior da mesma sessão. O aviso não traz `last_assistant_message` (medido no 2.1.335): a fala vem do fim do `transcript_path` (ver "Resumo do turno") |
| `Notification` (outros tipos) | ignorado |
| `StopFailure` | cartão "O turno falhou", com a mensagem do erro; fecha permissão e pergunta abertas da sessão, como o `Stop`. Com `error = "rate_limit"` e sessão do app, registra também a "parada por cota" (INA-F47) |
| `PostToolBatch` | fecha, sem decisão, a permissão e a pergunta abertas da mesma sessão e do mesmo agente (`agent_id`; ausente = agente principal): o lote de ferramentas terminou, nada dele espera mais |
| `PreToolUse` com `tool_name = mcp__ccd_session__start_session` e `tool_input.initiation = "offer"` | cria o cartão "Sessão sugerida" (corpo = `tool_input.title`; ações Abrir no Claude e Dispensar). Nasce aqui porque a chamada bloqueia até o operador escolher. Sai pelo `PostToolBatch` da mesma sessão e agente, `Stop`/`StopFailure`, `UserPromptSubmit`, `SessionEnd` (exceto `other`) ou Dispensar. Sem `initiation` ou com `user_asked`: ignorado |
| `PostToolUse` de `start_session` com `initiation = "own_initiative"` | cria o mesmo cartão se `tool_response` traz `task_[0-9a-f]+` (a proposta espera até 7 dias); resposta sem `task_` (recusada) não cria; a mesma proposta (sessão + `task_id`) não duplica |
| `PostToolUse` de `dismiss_task` (`tool_input.task_id`) ou de `start_session` com `tool_input.proposal_id` | fecha o cartão `own_initiative` com o `task_id` igual |
| `PreToolUse` com `tool_name = mcp__computer-use__request_full_control` (só Claude) | agenda o cartão "Pedido esperando no app Claude" (corpo "Assumir o controle da tela"; ações Abrir no Claude, que não decide, e Dispensar). Só aparece se a chamada seguir aberta 2 s depois. Sai pelo `PostToolUse`/`PostToolUseFailure` do mesmo `tool_use_id`, pelo `PostToolBatch` da mesma sessão e agente, `Stop`/`StopFailure`, `UserPromptSubmit`, `SessionEnd` (exceto `other`) ou Dispensar. Ver "Pedido de controle da tela" |
| `PreToolUse`, `PostToolUse` e `PostToolUseFailure` de qualquer outra ferramenta | não criam cartão; alimentam a vigia de sessão travada (ver "Sessão travada") |
| `UserPromptSubmit` | remove "sessão parada" e "turno falhou" da sessão (e o cartão `own_initiative` de sessão sugerida) |
| `SessionEnd` | remove "sessão parada" e "turno falhou" da sessão (e o cartão de sessão sugerida), **exceto** com `reason = "other"` (no app desktop é o app encerrando o processo ocioso; a sessão continua esperando) |
| `SessionStart` | ignorado |

Quando um evento que espera resposta chega, o aviso de "sessão parada" da mesma sessão sai (ela voltou a trabalhar).

**Decidido no app do Claude (INA-F11).** O hook roda em paralelo com o pedido nativo do app e só recebe o aborto do *turno*. Medido no Claude Code 2.1.335: interromper (Esc) derruba o hook em ~0,3 s e o cartão sai pelo EOF; Permitir ou Negar no app **não** derrubam o hook, e o cartão sai pelo `PostToolBatch` do agente: +0,14 s depois de Negar; depois de Permitir, quando a ferramenta termina (+1,65 s numa instantânea; uma ferramenta demorada segura o cartão até acabar). O `Stop`/`StopFailure` fecha o que sobrar da sessão. Não existe evento "permissão concedida" nem `tool_use_id` no `PermissionRequest`. A resposta que o Inari devolve ao hook depois disso é ignorada pelo Claude Code.

**Pedido de controle da tela (INA-F69).** O diálogo "Assumir o controle da tela? … [Negar] [Permitir para esta sessão]" é do app desktop do Claude (computer use), fora do sistema de permissões do Claude Code. Medido em 05/12/2026 em duas chamadas reais (modo `bypassPermissions`): o pedido gera só o `PreToolUse` de `mcp__computer-use__request_full_control` (`tool_input = {}`), quando o diálogo abre, e o `PostToolUse` quando o operador clica (+42 s e +2 min 27 s). Nenhum `PermissionRequest`, nenhum `Notification`. Por isso a ilha só avisa e leva ao app: um "permitir" no hook não fecha o diálogo, que espera o clique no app. A espera de 2 s evita o cartão piscando quando a aprovação da sessão já vale e a chamada volta na hora. Não medido: outros modos de permissão (se um `PermissionRequest` vier antes, o cartão de permissão normal aparece primeiro) e as outras ferramentas do computer use (`request_access`), fora deste item.

## Cartão e clique

- Cabeçalho: pasta (último componente) e os 6 primeiros caracteres da sessão (`sessaoDoApp` sem `local_`; fora do app desktop, `session_id`). A dica e o "Ver tudo" trazem a pasta inteira e o id completo.
- Resumo: corta acima de 240 caracteres ou de 6 linhas, termina em `…`, e então aparece "Ver tudo". A tela não corta o resumo por conta própria.
- `Edit`/`MultiEdit`/`Write`: o resumo é o caminho; o "Ver tudo" traz o conteúdo (`content`, ou cada `old_string` → `new_string`).
- Botão → decisão (`decisao(para:em:)`): Permitir → `allow`; Negar → `deny` com "Negado pelo operador no Inari"; Responder → as escolhas; Dispensar → sem decisão; Abrir no Claude → sem decisão para pedido que espera resposta (o aviso nativo assume; o cartão fica como "esperando você no app") e para sessão sugerida (o cartão sai com "Aberto no Claude": ele também está na conversa do app, e com a sessão já na frente o deep link não muda nada, INA-F22); nada para os outros avisos.
- Trava de clique: até 500 ms depois de qualquer mudança no que o painel ou o balão mostram, o clique é ignorado (o segundo clique de um clique duplo não cai no cartão que subiu).
- Cartão decidido fica 1 s no lugar, sem botões, com "Permitido", "Negado", "Respondido" ou "Dispensado", e só então sai. "Abrir no Claude" não decide: o cartão do pedido fica, solto no app; o de sessão sugerida fica 1 s com "Aberto no Claude" e sai.
- Pílula fechada, da esquerda para a direita: título do cartão do topo, selo do sino (laranja, com o número de cartões em "Precisa de você": pendências, lembretes, troca sugerida, cartões da caixa sem resposta e avisos do GitHub; some com zero; o sino pulsa a cada aviso novo), selo de perguntas (laranja, INA-F42) e anel de cota. Com a ilha aberta, o mesmo número fica no ícone do sino da barra de abas, como o das perguntas. Tocar no sino abre em "Precisa de você", nas perguntas abre em Perguntas, na cota abre em Contas; no resto da pílula, na última aba (INA-F46).
- Balão: pedido aberto (permissão, pergunta) não é trocado por outro que chega; o balão mostra "+N no painel". Aviso (sessão parada, turno falhou) dá lugar ao pedido novo.

## Socket

- Arquivo: `~/Library/Application Support/Inari/inari.sock`. Socket local (AF_UNIX), modo `0600`, em pasta `0700` (criada pelo app se faltar).
- Uma conexão por envelope. Linhas JSON terminadas em `\n`; linha maior que 4 MiB fecha a conexão sem resposta.
- Se outro Inari já atende no caminho, o segundo não sobe (`emUso`) e nunca apaga o arquivo do primeiro.

### Cliente para servidor: envelope

```json
{"id":"<UUID>","evento":{"hook_event_name":"PermissionRequest","session_id":"...","cwd":"/pasta/do/projeto","tool_name":"Bash","tool_input":{"command":"ls"}},"sessaoDoApp":"local_..."}
```

- `id`: UUID novo a cada chamada do hook.
- `evento`: o payload do Claude Code (campos acima).
- `sessaoDoApp`: variável de ambiente `CLAUDE_CODE_HOST_SESSION_ID`, ausente fora do app desktop. Se começa com `local_`, o link do cartão é `claude://claude.ai/epitaxy/<sessaoDoApp>`.
- `produto`: `"codex"` quando o hook foi chamado como `inari-hook codex`; ausente = Claude. Com `codex`, `sessaoDoApp` fica ausente mesmo que a variável exista (o Codex herda o ambiente de quem o abriu).

### Servidor para cliente

1. Assim que decodifica o envelope: `{"recebido":true}\n`.
2. Quando há decisão: uma linha JSON da `Decisao`, e fecha.

Decisão (formato do `Codable` do Swift):

- `{"permitir":{}}`
- `{"negar":{"mensagem":"..."}}`
- `{"responder":{"respostas":{"<texto da pergunta>":"<resposta>"}}}`
- `{"semDecisao":{}}`
- `{"permitirSempre":{"regras":[{"ferramenta":"Bash","conteudo":"swift test *"}]}}`

Eventos que não esperam resposta recebem `semDecisao` logo após a confirmação.

### Prazos

- Conectar: 100 ms. Confirmação `{"recebido":true}`: 300 ms depois de enviar; sem ela o hook desiste (um socket que aceita e não lê não segura o Claude Code).
- Evento que espera resposta: o cliente espera até **120 s** no total. O coordenador solta o hook antes, em **115 s** (`.semDecisao`, o aviso nativo do app assume), mas o cartão fica na ilha como "esperando você no app do Claude" (só Abrir no Claude e Dispensar). Ele sai por `PostToolBatch` do mesmo agente, `Stop`/`StopFailure`, `UserPromptSubmit` ou `SessionEnd` da sessão, ou por Dispensar.
- Evento que não espera: o cliente desiste em 200 ms no total.
- O `timeout` gravado no `settings.json` é 130 s para os dois eventos que esperam e 5 s para os demais.

### Saída do hook (stdout)

O hook sempre sai com código 0 e nunca escreve em stderr. Qualquer falha (app fechado, prazo, socket recusado) é silêncio: o Claude Code segue com o aviso nativo.

- `PermissionRequest` + permitir: `{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}`
- `PermissionRequest` + negar: o mesmo com `"behavior":"deny","message":"..."`.
- `PermissionRequest` + permitirSempre: `{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow","updatedPermissions":[{"type":"addRules","rules":[{"toolName":"Bash","ruleContent":"swift test *"}],"behavior":"allow","destination":"localSettings"}]}}}`. O hook recalcula a regra pelo evento e pelo produto; se não bate com a da decisão (ou é Codex), escreve só o `allow`.
- `PreToolUse` de `AskUserQuestion` + responder: `{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow","updatedInput":{...entrada original..., "answers":{"<pergunta>":"<resposta>"}}}}`. Só sai se `questions` é uma lista não vazia, há respostas e toda chave de resposta é o texto de uma pergunta; senão, nada é escrito. Múltipla escolha vira uma resposta com as opções separadas por `, `.
- `semDecisao`, evento que não espera ou combinação inesperada: nada é escrito.

## O que o Inari grava

| Onde | O quê |
|---|---|
| `~/Library/Application Support/Inari/` (0700) | pasta do app |
| `~/Library/Application Support/Inari/inari.sock` (0600) | o socket; removido ao sair |
| `~/.claude/settings.json` | só a chave `hooks`, quando o operador clica em Instalar/Remover hooks |
| `~/.claude/settings.json.bak-inari-AAAAMMDD-HHMMSS` | cópia do arquivo antes de cada mudança |
| `~/.codex/hooks.json` (`$CODEX_HOME/hooks.json` quando a variável existe) | só a chave `hooks`, quando o operador clica em Instalar/Remover hooks do Codex; ver "Codex" |
| `~/.codex/hooks.json.bak-inari-AAAAMMDD-HHMMSS` | cópia do arquivo antes de cada mudança |
| `~/Library/Application Support/Inari/hook/inari-hook` | cópia fixa do `inari-hook` para o Codex: criada ao Instalar hooks do Codex, atualizada a cada abertura do app quando já existe |
| `~/Library/Application Support/Inari/caixa/entrada/` e `saida/` (0700) | criadas se faltarem; ver "Caixa de cartões" |
| `~/Library/Application Support/Inari/caixa/saida/<id>.json` (0600) | a resposta do operador a um cartão da caixa |
| `UserDefaults`: `inari.github.vistos` | chaves dos avisos do GitHub dispensados; ver "GitHub" |
| Itens de login do macOS | só se o operador liga "Abrir no login" (`SMAppService`) |

Os cartões de hook ficam só na memória: reiniciar o app os perde. Os da caixa por arquivo voltam, porque moram na `entrada/`.

### Hooks gravados

Cada evento recebe uma entrada `{"type":"command","command":"\"<.app>/Contents/Helpers/inari-hook\"","timeout":N}`:

| Evento | matcher | timeout |
|---|---|---|
| `PermissionRequest` | todos | 130 |
| `PreToolUse` | todos | 130 |
| `Notification`, `Stop`, `StopFailure`, `SessionStart`, `SessionEnd`, `UserPromptSubmit`, `PostToolBatch`, `PostToolUse`, `PostToolUseFailure` | todos | 5 |

Uma entrada por evento, todas sem matcher (INA-F51): a vigia de sessão travada precisa do começo, do fim e da falha de toda ferramenta. A pergunta (`AskUserQuestion`) e a sessão sugerida (`start_session`, `dismiss_task`) chegam pela mesma entrada; o hook decide pelo `tool_name`, e evento que não espera sai em ~5 ms. O instalador limpa as do Inari uma vez por nome de evento e depois grava todas. Instalação anterior (com matcher ou sem `PostToolUseFailure`) conta como "não instalada" até o operador clicar Instalar de novo. Decisão: `docs/adr/2026-12-04-hooks-de-toda-ferramenta-para-sessao-travada.md`.

A tela de ajustes lista estes eventos (derivados de `InstaladorDeHooks.eventosGravados`) antes de instalar.

## Caixa de cartões

Contrato aberto para qualquer ferramenta deixar uma pergunta na ilha, sem o Inari conhecer quem pergunta. Só arquivo: o Inari **nunca executa comando** vindo de um cartão.

Pasta: `~/Library/Application Support/Inari/caixa/`.

| Quem | Faz |
|---|---|
| Produtor (a ferramenta) | grava `entrada/<id>.json`; lê `saida/<id>.json`; apaga a entrada (e a saída) quando consumir a resposta ou quando a pergunta for respondida por outro caminho |
| Inari | lê `entrada/`, mostra o cartão, grava `saida/<id>.json` quando o operador responde. **Nunca apaga** nada em `entrada/` nem em `saida/` |

### Entrada: `entrada/<id>.json`

```json
{
  "versao": 1,
  "id": "INA-Q12",
  "origem": "kit-orquestracao",
  "titulo": "Publicar o release hoje?",
  "corpo": "O caso, em português de quem está de fora.",
  "seNaoDecidir": "O que acontece se ninguém responder.",
  "recomendacao": "A recomendação, com o motivo.",
  "projeto": "inari",
  "resposta": { "tipo": "texto", "padrao": "Sim, siga a recomendação." },
  "criadoEm": "2026-12-04T09:15:00-03:00",
  "expiraEm": null
}
```

| Campo | Obrigatório | Regra |
|---|---|---|
| `versao` | sim | `1`; outro valor recusa o cartão |
| `id` | sim | `[A-Za-z0-9._-]`, 1 a 128 caracteres, sem começar por `.`; **igual ao nome do arquivo** sem `.json` |
| `titulo` | sim | não vazio |
| `resposta.tipo` | sim | `texto`, `opcoes` ou `aviso` |
| `resposta.padrao` | não | em `texto`: a resposta do botão "Seguir a recomendação" (sem ele, "Sim, siga a recomendação."); em `opcoes`: a opção destacada, só se for uma das `opcoes` |
| `resposta.opcoes` | em `opcoes` | lista não vazia de textos não vazios; cada opção vira um botão |
| `origem`, `corpo` | não | ausentes viram `""` |
| `seNaoDecidir`, `recomendacao`, `projeto` | não | aparecem no cartão quando presentes |
| `criadoEm`, `expiraEm` | não | ISO 8601 com fuso (com ou sem fração de segundo); data inválida conta como ausente. `expiraEm` no passado: sem cartão |

Campos desconhecidos são ignorados. Arquivo inválido, maior que 64 KiB, oculto (`.` no começo) ou sem `.json` é ignorado sem aviso. Grave por arquivo temporário (nome começando por `.` ou sem `.json`) e `rename`: um arquivo meio escrito só aparece quando ficar inteiro.

### Saída: `saida/<id>.json`

```json
{"id":"INA-Q12","respondidoEm":"2026-12-04T09:20:31-03:00","resposta":"Sim, siga a recomendação.","versao":1}
```

- Chaves em ordem alfabética, uma linha, arquivo 0600 gravado por temporário + `rename`.
- `respondidoEm` no fuso de São Paulo.
- `resposta`: o texto escrito, a opção clicada, o `padrao` (ou "Sim, siga a recomendação.") no botão da recomendação, ou "Ciente" em `aviso`.

### Na ilha

- Cartão na aba "Precisa de você", depois dos lembretes e antes dos cartões de hook, na ordem de `criadoEm` (sem data por último). Conta nos avisos da pílula, abre a ilha e toca o som como um aviso novo.
- Mostra `projeto · id`, `titulo`, `corpo`, "Se não decidir" e "Recomendação".
- `texto`: botão "Seguir a recomendação" e um campo com "Enviar" (Enter também envia). `opcoes`: um botão por opção. `aviso`: "Ciente".
- Respondido: o cartão fica 1 s com "Respondido" (ou "Ciente") e sai. Uma entrada com `saida/<id>.json` já gravada não volta como cartão, nem depois de reiniciar o app.
- Apagar a entrada tira o cartão. A pasta é vigiada por evento; sem evento, relida a cada 60 s (para o `expiraEm` vencer).
- A trava de clique de 500 ms vale também aqui.
- Para o atalho de teclado: `ModeloDoApp.aceitarRecomendacao(_:mudouEm:)` responde com a resposta da recomendação; em `opcoes` sem `padrao` válido não faz nada.

## Perguntas do kit

A aba "Perguntas" lista e responde as perguntas do kit `orquestracao` (INA-F36). O Inari **só lê e responde**.

### Fonte

- Raiz do kit: `ICHIKAWA_HOME` se definido e não vazio; senão `~/.claude/ichikawa`. Perguntas em `<raiz>/perguntas/<projeto>/Q<n>.json`.
- Ignorados: subpasta `arquivo/`, arquivos `*.tmp`, nomes fora de `^Q\d+\.json$`, pasta de projeto fora de `^[\w.-]+$` ou começada por `.`, arquivo acima de 256 KiB, JSON inválido ou sem `id`.
- Campos lidos: `id`, `titulo`, `caso`, `seNaoDecidir`, `recomendacao`, `item`, `sessao`, `estado`, `criadoEm`. Segue o contrato versão 1 do kit (`perguntas/<projeto>/Q<n>.json` e `siglas.json` no `docs/contratos.md` do ichikawa-plugins). Campo de texto ausente vira texto vazio; `estado` ausente ou fora de `aberta|respondida|descartada` tira o arquivo da lista. Só as `aberta` aparecem.
- Sigla (`INA-Q24`): a de `<raiz>/siglas.json` (`{projeto: "SIG"}`, só vale `^[A-Z0-9]{3}$`); sem ela, as 3 primeiras letras/dígitos do nome em maiúsculas, completadas com `X` (a regra de `sigla()` do kit). Grupos por sigla, pela pergunta mais antiga de cada um.
- Vigia por FSEvents na raiz do kit (filtra caminhos de `perguntas/`), mais releitura a cada 60 s (cobre o kit instalado depois do Inari e o `siglas.json`).

### O que o Inari grava

| Gesto | Campos alterados |
|---|---|
| Aceitar recomendação | `estado: "respondida"`, `resposta: "Sim, siga a recomendação."`, `respondidaEm` (hora do clique), `atualizadoEm`, `lida: false`, `via: "inari"` |
| Responder | o mesmo, com o texto escrito em `resposta` |
| Dispensar | `estado: "descartada"`, `atualizadoEm` |

- Relê o arquivo antes de gravar: se já não estiver `aberta` (respondida pela página ou pela CLI), não grava e o cartão sai da lista, sem erro.
- Grava como o kit: arquivo temporário `<arquivo>.<pid>.tmp` + `rename`, JSON com 2 espaços e `\n` no fim, campos desconhecidos e a ordem das chaves preservados, permissões do original mantidas. Datas em ISO com milissegundos e `Z`.
- Gravou: o cartão sai da lista na hora, sem esperar a releitura (INA-F76). Falhou: o cartão fica, com o aviso do erro no topo da aba. A trava de clique de 500 ms vale aqui também.
- O campo de resposta aceita ⌘V, ⌘C, ⌘X, ⌘A, ⌘Z e ⇧⌘Z: o app é `.accessory`, sem barra de menus visível, e instala um `mainMenu` com o menu Editar só para dar rota a esses atalhos (vale para todo campo de texto do Inari).

### O que o Inari não faz

- Não cria a pasta `perguntas/` nem a raiz do kit, não cria nem numera perguntas.
- Não entrega a resposta à sessão: o kit entrega sozinho a pergunta `respondida` com `lida: false` e `respondidaEm` de até 30 min (o `perguntas contar` da barra, a cada 30 s; ICH-F62).

### Aviso e aba

- A primeira leitura depois de o app abrir (ou de a pasta do kit reaparecer) só registra o número: a pílula mostra direto o selo (INA-F62). Depois dela, o número subindo mostra por 5 s "N perguntas pendentes" (ou "1 pergunta pendente") no lugar do título da pílula fechada. Visível, o N troca sem renovar o prazo; subir recomeça os 5 s; zero esconde.
- Tocar na pílula com o aviso na tela abre a ilha na aba Perguntas. O aviso não conta nos avisos da pílula, não acende o ponto, não abre a ilha sozinho e não toca som.
- O kit também grava um cartão na caixa (`origem: "kit-orquestracao"`) a cada `perguntas nova`. Com a aba Perguntas no ar, o Inari esconde esses cartões da lista e da contagem: a pergunta aparece uma vez só e não recebe duas respostas. Sem a aba (sem `perguntas/`), a caixa continua sendo o caminho.
- A leitura da pasta roda fora da thread principal e guarda o resultado por arquivo (data de modificação + tamanho): só relê o arquivo que mudou, porque o kit nunca apaga pergunta.
- Sem a pasta `perguntas/` (kit não instalado) a aba e o aviso não aparecem; se ela passa a existir, a aba aparece sem reiniciar o app.

## Sessões (INA-F60, INA-F72)

A aba "Sessões" mostra, nesta ordem: **Ativas** (todas as sessões vivas do app Claude, com ou sem item do kit, agrupadas por projeto, com a esteira de etapa nas que têm item), **Na fila sem dona** (itens sem dona de todos os projetos numa lista só, com o projeto de cada um) e **Entregues** (o uso do computador fica na aba Uso, INA-F73). Funciona **sem o kit**: as sessões vêm do próprio app Claude; o kit só acrescenta itens, etapa, custo, perguntas e o modo ausente. A sigla do kit aparece só no código do item (`INA-F7`), nunca como cabeçalho. O Inari **só lê**: não grava nada em `<raiz>/` (nem `sessoes-procuradas.json`) nem em `claude-code-sessions/`. Por que a regra foi portada: [ADR](adr/2026-12-05-sessoes-e-uso-portados-do-painel.md).

### Sessões do app Claude (sem o kit)

- `~/Library/Application Support/Claude/claude-code-sessions/<conta>/<org>/local_*.json`, só a conta ativa (`lastKnownAccountUuid` do `config.json`); sem conta ativa, todas. Campos: `sessionId`, `title`, `originCwd` (senão `cwd`), `isArchived`, `lastActivityAt` e `archiveSetAtMs` (ms), `prs[]` (o último com `prNumber`, e seu `state`), `cliSessionId`. Cache por caminho, data e tamanho.
- A mesma sessão em várias orgs (a troca de conta copia a entrada): vale a de maior `max(lastActivityAt, archiveSetAtMs)`.
- Rodando = turno aberto no transcrito `~/.claude/projects/<pasta>/<cliSessionId>.jsonl` mexido nos últimos 30 min (a regra da retomada).
- Link: `claude://claude.ai/epitaxy/<sessionId>`.
- Com `sessoes-do-app.json` do kit fresco (até 3 min), a sessão dele substitui a lida (vale o `isRunning` e o PR dele) e a que só ele traz entra; velho, é ignorado.
- Projeto: último nome da pasta, agrupado sem caixa (`Izanagi` = `izanagi`); sessão sem pasta vai para "Sem pasta".

### Fonte

- `itens/<projeto>/F<n>.json`: `id`, `titulo`, `etapa`, `sessao`, `pr`, `historico[].{etapa,em}`, `criadoEm`, `atualizadoEm`, `andamento.{feito,falta,em}`, `entrega.{desfecho,resultado,medido,naoMedido,proximos[],em}`. Mesmas exclusões das perguntas (`arquivo/`, nome fora de `^F\d+\.json$`, acima de 256 KiB, JSON inválido). Cache por caminho, data e tamanho: só relê o arquivo que mudou.
- `custo/<projeto>/F<n>.json`: `totais.{equivalente,chamadas,compactacoes,contextoMax}`.
- `sessoes-do-app.json` (gravado pela barra do mod; só corrige as sessões do app, ver acima): `lidoEm` e `sessoes[].{sessionId,title,cwd,originCwd,isArchived,isRunning,prNumber,prState,lastActivityAt,link}`. Projeto da sessão = último nome da pasta (`…/.claude/worktrees/<n>` conta como o repositório). `link` só vale `claude://…`.
- `ausente.json` (gravado pela barra do mod): `ligado`, `desde`, `ate`, `por`. O interruptor fica na barra; a aba só mostra o estado, e sem o arquivo não mostra o chip.
- `perguntas/` abertas, para o estado "esperando você".
- Vigia por FSEvents na raiz do kit (filtra `itens/`, `custo/`, `perguntas/`, `sessoes-do-app.json`, `ausente.json`); sem evento, as sessões do app a cada 15 s e o kit inteiro a cada 60 s. A aba existe com `<raiz>/itens/` **ou** com `claude-code-sessions/`.

### Regras (porte de `lib/sessoes.mjs`)

- Entregue: item com `entrega` de até 30 dias (data `entrega.em`, senão `atualizadoEm`), do mais recente; 10 visíveis e "Ver mais".
- Vivo: etapa fora de `feito|parado|descartado`. Sem `sessao`: vai para "Na fila sem dona", por projeto e número.
- Ativas: um grupo por projeto, os de cartão mais urgente primeiro, depois pelo nome; no grupo, os itens do kit (por urgência e número) e depois as outras sessões vivas (da atividade mais recente).
- Estado, a primeira regra que casa: pergunta aberta do item → esperando você; com o status do app fresco (`lidoEm` até 3 min): dona arquivada com PR mergeado → falta fechar; arquivada → parada; fora do app → parada; não rodando e quieta há mais de 30 min → parada; depois a etapa: `pr` → no PR, `revisao` → em revisão, senão trabalhando.
- Dona: a sessão do `item.sessao`, se não arquivada; senão a sessão aberta do mesmo projeto cujo título começa por `SIG-F<n>` (sem continuar em dígito).
- Tempo por etapa: pelo `historico`; etapa que volta soma; a atual conta até agora.
- Custo: "926k tokens-equivalentes · 48 chamadas · 0 compactações · contexto máx. 156k".

### Uso do computador (porte de `lib/uso.mjs`)

- Aba própria "Uso" (INA-F73; antes, seção da aba Sessões). Só coleta com a ilha aberta na aba Uso: `ps -A -o pid=,ppid=,pcpu=,rss=,etime=,args=` a cada 5 s (amostra vale 4 s, prazo 5 s).
- Agrupa por responsável: a sessão do Claude dona da árvore (pela variável `CLAUDE_CODE_HOST_SESSION_ID` lida com `ps -E` só das raízes; nada além do id sai do ambiente), App Claude, Docker, máquina virtual, apps, Sistema (macOS) e o próprio Inari. CPU em % da máquina (dividida pelos núcleos), memória pelo RSS. Até 8 grupos e "mais N grupos".
- Pílula fechada (ajuste "Mostrar CPU e memória com a ilha fechada", `usoNaBarra`, desligado por padrão): `CPU 12% · 18,3 GB`, lidos pelo Mach a cada 2 s só com o ajuste ligado e a ilha fechada (`host_statistics` de CPU e `HOST_VM_INFO64`; memória = app + presa + comprimida, a "Memória usada" do Monitor de Atividade, menor que a soma de RSS da aba). Não usa o `ps`: ~0,07 s de CPU por chamada contra microssegundos. O toque abre a aba Uso.

## Contas

A aba Contas lê e grava os logins do app do Claude. Durante o período em paralelo com o plugin, a pasta de logins é a do Claude Account Switcher (`~/.claude-account-switcher/`), para a página de contas do plugin e o Inari enxergarem as mesmas contas.

### Pasta de logins (`~/.claude-account-switcher/`)

| Arquivo | O que o Inari faz |
|---|---|
| `estado.json` (2 espaços) | lê a lista de contas (a conta ativa vem do `config.json` do app; o `estado.json` só a grava) e grava a ativa e as contas salvas. Preserva campos desconhecidos; se estiver torto, recusa em vez de sobrescrever |
| `contas/<uuid>/config.json` | o login guardado da conta (só as 3 chaves do login) |
| `contas/<uuid>/Cookies`, `Cookies-journal` | os cookies guardados da conta |
| `backups/<AAAAMMDD-HHMMSS-mmm>/` | cópia do `config.json` e dos cookies do app antes de cada troca; ficam os 10 mais novos |
| `troca.lock` | trava de uma troca por vez (0600, contém o pid). Pid vivo recusa a troca; pid morto ou ilegível é retomado |
| `lista.json` (2 espaços) e `lista-reserva/` | `lista.json`: resíduo por conta (conversas que faltam pelo nome), sem segredo. `lista-reserva/`: as entradas tiradas da lista de uma conta por terem sido apagadas noutra conta |

Tudo é gravado por arquivo temporário e `rename`, com permissão 0600 (pastas 0700).

### Pasta do app (`~/Library/Application Support/Claude/`)

- `config.json`: indentado com tabulação, sem `\n` final. Cada leitura é conferida de ida e volta, byte a byte (relê, reescreve em memória e compara); formato desconhecido recusa antes de fechar o app.
- As 3 chaves do login trocadas: `oauth:tokenCache`, `oauth:tokenCacheV2`, `lastKnownAccountUuid`. Nenhuma outra chave muda.
- Cookies (`Cookies`, `Cookies-journal`) na raiz da pasta, ou em `Network/` quando essa pasta existe.
- `claude-code-sessions/`: a lista de conversas de cada conta/organização. A troca copia para a conta nova as conversas que faltam e marca para retomar as que o fechamento cortou no meio do turno (`interruptedByQuitAt`, `interruptedUnseenResume`, `interruptedAwaitingPerson`).

### Troca

1. Confere a conta, o login guardado e o formato do `config.json`; pega o `troca.lock`.
2. Fecha o app (pede para sair com até 10 s de resposta do `osascript` e espera até 20 s; passados os 20 s vem `pkill -9` e mais 10 s; cada comando tem prazo próprio; sem cancelamento; se não fechar, nada é gravado e o app não é aberto), faz o backup, guarda o login de quem sai, põe o de quem entra, copia a lista de conversas e anota a ativa no `estado.json`.
3. Falha ao gravar o login volta o backup. Falha ao anotar a ativa no `estado.json` não desfaz a troca (a ativa vem do `config.json`), como no "Adicionar conta". Marca a retomada das cortadas e abre o app, aconteça o que acontecer.

A troca varre o acervo de conversas 2 ou 3 vezes (~29 s cada no acervo real): pode levar 1 a 2 min. A confirmação confere antes as conversas no meio de um turno (~3 s) e só aceita o clique 0,5 s depois de pronta.

### Adicionar conta

Botão **Adicionar conta** na aba Contas. É o "adicionar e voltar" da página de contas: o Claude termina na conta em que estava.

1. Confere o formato do `config.json` e que há uma conta aberta no Claude (sem conta aberta não há para onde voltar: recusa sem fechar nada). Pega o `troca.lock` e só solta no fim.
2. Fecha o Claude, faz o backup, guarda o login da conta atual e tira o login do app (as 3 chaves do `config.json` e os cookies). No `estado.json`, `ativa` vira `""` enquanto espera. Abre o Claude, que mostra a tela de entrada. Se ele não abrir sozinho, a espera segue e a aba pede para abri-lo à mão.
3. Espera até 15 min alguém entrar (olha o `config.json` a cada 2 s). **Cancelar** na aba interrompe a espera.
4. Quando a conta entra, espera 8 s (o app termina de gravar o login), fecha o Claude de novo, faz outro backup, guarda o login dela em `contas/<uuid>/` e anota a conta no `estado.json` (nome = começo do uuid até alguém dar nome). Se o login novo não grava, a volta acontece mesmo assim.
5. Põe de volta o login da conta de antes, marca `ativa` com ela, marca a retomada das conversas que o 1º fechamento cortou e abre o Claude.
6. Prazo ou Cancelar sem ninguém entrar: os passos 4 e 5 rodam sem guardar conta nova, e o Claude volta para a conta de antes.

Se o Claude não reabre na volta, a mensagem do desfecho pede para abri-lo à mão; se o login de antes não volta, a mensagem diz que ele continua guardado e que dá para trocar para ele na aba.

Ao fim, a aba diz `Conta adicionada. Agora dê um nome a ela.` e abre a caixa de nome na linha nova; se a pessoa entrou com a mesma conta, o login dela é atualizado e a aba diz isso.

O Inari não grava o `adicionar.json` da página: enquanto o Inari adiciona, a página vê só a trava presa ("outra troca em andamento"), e o Cancelar dela não age sobre o Inari.

### Dar nome

Clique no nome da conta (ou menu de contexto → **Dar nome**). Grava `nome` na conta do `estado.json`, mantendo `salvoEm` e os campos desconhecidos; conta que ainda não está lá entra com `salvoEm: null`, como na página.

- Até 40 letras depois de tirar os espaços das pontas; vazio recusa.
- Nome igual ao de outra conta (sem diferenciar maiúscula, incluindo o começo do uuid das contas sem nome) recusa.
- `estado.json` torto recusa sem gravar.
- Com o `troca.lock` de pid vivo (troca ou adicionar em andamento, do Inari ou da página) recusa, como a página: a troca regrava o `estado.json` que leu antes e apagaria o nome.

### Cotas

- Cache `~/Library/Application Support/Inari/cotas.json` (0600): por conta, uso e renovação da janela de 5 h e da semana, hora da leitura, e-mail da conta, erro e "tentar depois". Nunca guarda token nem senha.
- Uso de janela fica sempre entre 0 e 100: valor fora disso, da rede ou do cache, é limitado (100,4 → 100; negativo → 0; não numérico finito → erro de formato, como antes) (INA-F86).
- API lida: `GET https://api.anthropic.com/api/oauth/usage` (e `/api/oauth/profile`), só leitura, com `Authorization: Bearer` e o cabeçalho `anthropic-beta: oauth-2025-04-20`. Não envia prompt nem gasta cota.
- A senha do Keychain ("Claude Safe Storage") só é pedida por gesto do operador (botão Ler cotas), vem pelo comando `security` e fica só em memória: dela sai a chave de 16 bytes que abre os logins, e a senha é descartada.
- Chave guardada (INA-F31, ADR `docs/adr/2026-12-04-chave-das-cotas-no-ajudante-fixo.md`): depois de uma leitura em que a chave abriu pelo menos um login, ela vai para o Keychain pelo ajudante fixo `~/Library/Application Support/Inari/cofre/inari-cofre-v<N>` (item "Inari: chave das cotas", serviço `dev.ichikawa.inari.chave-das-cotas`). Ao abrir, o Inari a retoma sem pedir nada e lê todas as contas logo. Chave que não abre nenhum login sai da memória e do Keychain; conta em espera por 429 conta como não verificada, então a rodada com ela em espera não descarta a chave (INA-F86). O ajudante só atende o Inari assinado com a identidade local e nunca abre aviso do macOS; build ad hoc ou `swift run` não usam o cofre (voltam ao gesto).
- Com a chave pronta, a conta em uso é relida a cada 1 min e as outras a cada 5 min (contando da última ida à rede de cada uma); a conta em "tentar depois" (429) espera o prazo. Sem a chave (nada guardado, ou ajudante novo), nada é relido até o gesto.
- Leitura da conta em uso com mais de 10 min (sem a senha, o laço só remonta as linhas a cada minuto para a idade andar): a pílula mostra o % em cinza e a dica "Leitura parada desde HH:MM · abra Contas e clique em Ler cotas".

### Previsão do fim da cota (INA-F55)

- Só a janela de 5 h da conta em uso (Claude e Codex). Cada leitura nova (`lidaEm` diferente) entra numa série em memória; a série zera quando o uso cai mais de 1 ponto ou a renovação muda 10 min ou mais (janela nova), e só guarda os últimos 30 min.
- Reta por mínimos quadrados: prevê só com 4 leituras ou mais, cobrindo 10 min ou mais, a última com até 10 min, ritmo de 0,05%/min ou mais e R² ≥ 0,8. A hora parte da última leitura: `lidaEm + (100 − uso) / ritmo`. Previsão que cai na renovação ou depois não existe.
- Linha na aba Contas, sob a conta em uso: "acaba ~21:40 no ritmo atual".
- Aviso: com o ajuste "Sugerir troca de conta" ligado, quando faltam 20 min ou menos, o cartão da troca sugerida vira "A cota vai acabar" / "No ritmo atual, a cota de X acaba às 21:40 (renova às 22:10)." mais a conta com folga (e o botão "Trocar para Y") ou "Nenhuma outra conta tem folga agora.". Um aviso por janela; outro só se a previsão adiantar 15 min ou mais. Se o cartão do limite e o da previsão chegam juntos, fica o da previsão.
- Prova manual: `INARI_SERIE_DA_COTA="50,53,…,80"` (um valor por minuto terminando na abertura, renovação em +90 min) fica no lugar da série da conta Claude em uso até envelhecer (10 min).

### Mensagens de erro da troca e do adicionar

| Erro | Mensagem |
|---|---|
| `contaDesconhecida` | Essa conta não existe na lista. |
| `semLogin` | Essa conta não tem login guardado. Use Adicionar conta, aqui na aba Contas, e entre com ela no Claude. |
| `semAtiva` | O Claude não está com nenhuma conta aberta, então não há para onde voltar. Entre no Claude com a sua conta e tente de novo. |
| `prazo` | A outra conta não entrou em N min; o Claude voltou para a conta de antes. |
| `cancelado` | Cancelado; o Claude voltou para a conta de antes. |
| `naoGuardou` | Não consegui guardar o login da conta que entrou; o Claude voltou para a conta de antes. |
| `formato` | O config.json do Claude está num formato que o Inari não conhece; nada foi gravado. |
| `ocupado` | Outra troca está em andamento (processo N); espere ela terminar. |
| `naoFechou` | O Claude não fechou; nada foi gravado. |
| `naoAbriu` | Não consegui abrir o Claude. Abra-o à mão. |
| `abriuNao` | A troca foi feita, mas não consegui abrir o Claude. Abra-o à mão, sem voltar o backup. |
| `falhou` | Texto próprio, sem config nem token: config.json ausente, backup que falhou, login que não gravou, conta que mudou durante a troca, volta do backup que também falhou (com o caminho do backup) |

Ao fim, a aba mostra `Agora na conta <nome>.` (mais ` N conversas retomadas.` quando houver) ou `Essa conta já está ativa.`

## GitHub

- Comando: `gh api -i 'notifications?participating=true&per_page=50'` (só leitura, uma página), rodado sem shell e com prazo de 20 s; o stderr vai para `/dev/null`. O `gh` é procurado em `/opt/homebrew/bin`, `/usr/local/bin` e no `PATH`, a cada leitura que parte de "Ler agora" ou da abertura do app.
- Intervalo: `max(X-Poll-Interval, 60 s)`, com `If-None-Match` e `If-Modified-Since`. A resposta 304 (o `gh` sai com código 1) é "sem mudança".
- Recorte: só não lidas, com motivo `mention`, `team_mention`, `review_requested` ou `author`. Só github.com.
- O token fica com o `gh`: o Inari não o lê, não o grava e não o mostra. Os erros na tela são textos fixos (`gh` ausente, `gh` sem login, falha de leitura).
- O Inari grava só `inari.github.vistos` em `UserDefaults` (chaves `id@updated_at` dos avisos dispensados; ficam as que vieram na última leitura e as de atividade dos últimos 30 dias) e o ajuste `github` dentro de `inari.ajustes` (ligado por padrão).
- Sem `gh` ou sem login, os cartões somem; falha passageira (rede, 403) mantém os que estavam.
- Dispensar só esconde no Inari; a notificação continua como estava no GitHub. Aviso dispensado que ganha atividade nova (`updated_at` maior) volta.
- "Abrir" usa um link `https://github.com/<dono>/<repo>[/pull|issues/<n>]` montado pelo Inari a partir de campos validados, nunca a URL da resposta.

## Botões do app do Claude (Acessibilidade)

- Só para a proposta `own_initiative` (com `task_…`); a `offer` continua com "Abrir sessão" e Dispensar. Exige a permissão de Acessibilidade do Inari; sem ela, o cartão é o de antes.
- Liga a árvore web do Electron com `AXManualAccessibility` (1ª leitura ~3 s, depois ~0,2 s). O cartão só existe na árvore com a sessão de origem aberta (o Inari abre o deep link antes).
- Grupo: `AXGroup` com título `^\d+ tarefas? sugeridas?$`. Filhos diretos, por cartão pendente: `AXPopUpButton` (título da proposta) → `AXButton` `Descartar sugestão <título>` → `AXPopUpButton` `Opções` → `AXButton` `Fazer aqui` → `AXButton` `Criar sessão`. Cartão resolvido não tem botões.
- Regra: soma os alvos de todos os grupos e só aperta (`AXPress`) com exatamente 1; zero ou 2+ (título repetido) não aperta nada. Tentativas a cada 150 ms por até 4 s.
- Nunca `AXRaise`, foco, posição ou tamanho de janela.
- Não achou, conversa virtualizada ou sem permissão: o cartão mostra "Não achei o botão; abri a sessão". Só os textos PT-BR do app.

### Num clique só (INA-F20)

- `PermissionRequest` de `start_session` com `initiation = "own_initiative"`, com a permissão de Acessibilidade e o hook ainda vivo: o cartão já é "Sessão sugerida" (corpo = `tool_input.title`) com Criar sessão, Fazer aqui, Descartar e Abrir sessão.
- Criar sessão / Fazer aqui: o hook responde `allow` e o cartão, com o mesmo id, vira "Aprovado; apertando … no app…" sem botões. O `PostToolUse` da mesma sessão e do mesmo título traz o `task_…` para esse cartão (não nasce outro) e o Inari aperta o botão como acima. `PostToolUse` sem `task_…` ou `Stop`/`StopFailure` antes dele: o cartão sai, sem aperto.
- Descartar: o hook responde `deny` com "O operador descartou esta sugestão de sessão no Inari; não a proponha de novo." Nenhum cartão nasce no app.
- Abrir sessão: solta o hook como nas outras permissões. Hook vencido (115 s): o cartão vira o lembrete de sempre, e um clique atrasado não aprova nem aperta nada.
- `offer`, `user_asked` e sem Acessibilidade: o cartão "Iniciar sessão" de sempre (Permitir / Negar).

## Enviar mensagem a uma sessão (INA-F47)

Peça reaproveitável: `EnviaMensagem` (núcleo, `EnvioDeMensagem.swift`) e `EnviadorDoClaude` (app, pela Acessibilidade). Decisão em `docs/adr/2026-12-04-enviar-mensagem-pela-acessibilidade.md`.

- Só sessão do app do Claude com id `local_<uuid>` (`linkSeguroDaSessao`); outro formato → `sessaoInvalida`. CLI no terminal e Codex: não há envio.
- Sem a permissão de Acessibilidade do Inari → `semPermissao`, sem abrir nada.
- O operador digitando no Claude (Claude na frente e tecla há menos de 5 s): espera até 30 s ele parar; senão `ocupado`, sem abrir nada. Confere de novo logo antes de escrever.
- Passos: guarda a conversa que está na tela (`AXWebArea.AXURL`); abre `claude://claude.ai/epitaxy/<id>`; a cada 150 ms, por até 8 s, espera haver exatamente uma `AXWebArea` com `AXURL` = `https://claude.ai/epitaxy/<id>` e, dentro dela, exatamente um `AXTextArea` de título `Prompt` (senão `naoAchou`); campo com texto além de espaços e quebras de linha → `rascunho`, sem escrever; põe o texto no `AXValue`; por até 2 s procura o `AXButton` `Enviar` (ou `Send`, por título ou descrição) até 6 níveis acima do campo, sem sair dessa `AXWebArea`, e dá `AXPress`; por até 2 s espera o campo esvaziar → `enviou` (senão `naoAchou`, e o campo é limpo se ainda tiver só o texto do Inari).
- Depois de abrir o link, em qualquer desfecho, reabre a conversa que estava na tela, se era outra `/epitaxy/…`.
- Nunca `AXRaise`, foco, posição ou tamanho de janela. O link abre com `OpenConfiguration.activates = false` (o Claude não vem para a frente); ~0,5 s até a conversa, ~0,9 s no total.
- Um envio por vez: o app passa todo envio pelo `EnvioEmSerie` (núcleo), que a retomada e a resposta pela ilha dividem. Só os textos do app em PT-BR ou inglês (`Prompt`, `Enviar`/`Send`).

## Responder pela ilha (INA-F56)

- **Quem tem o campo:** o cartão "Esperando você" (cartão normal, não a linha do compacto) de sessão do app do Claude com `sessaoDoApp` `local_<uuid>` (`ModeloDeCartao.aceitaResposta`). Codex e CLI no terminal não têm: a peça da F47 não envia para eles (não há campo `Prompt` nem deep link `local_…` a conferir).
- **Foco:** o campo "Responder…" só pega o teclado no clique (a ilha aberta sozinha vira janela-chave nesse momento, como o campo da caixa por arquivo). Enter envia; Esc limpa e solta o campo; outro Esc fecha a ilha e devolve o teclado. O envio abre o deep link com `activates = false`: o Claude não vem para a frente.
- **Respostas rápidas** (`respostasRapidas(fala:pergunta:)`), só com pergunta final (`?`): linhas `A)`, `(A)`, `A.`, `A:` ou `A -` em sequência a partir de A (2 a 4, com marcador de lista e `**` opcionais) → botões `A`…`D`; senão `A` e `B` soltos na pergunta com ` ou ` → `A`, `B`; senão `(sim/não)`/`(s/n)` ou primeira palavra numa lista fixa de verbos (posso, sigo, mergeio…) sem ` ou ` → `Sim`, `Não`. O clique envia o rótulo como está.
- **Desfechos:** durante o envio o cartão fica segurado em "Enviando…" (`Caixa.segurar`): o `UserPromptSubmit` da própria resposta o tiraria da lista antes do fim. Enviou → "Enviado" e sai em 1 s. Falhou → volta ao campo, com o texto, e uma linha laranja (`mensagemDoEnvio`): sem permissão de Acessibilidade, rascunho na sessão, operador digitando no Claude, sessão não achada.

## Retomar quando a cota volta (INA-F47)

- **Parada por cota:** `StopFailure` com `error = "rate_limit"`, produto Claude e `sessaoDoApp`. Guarda sessão, pasta, hora, `transcript_path` e a hora de renovação lida de `last_assistant_message` ou `error_details` (`You've hit your … limit · resets 3pm (America/Sao_Paulo)`; formatos `3pm`, `9:30am`, `Dec 9 at 9am`). Nova parada da mesma sessão substitui a anterior.
- **Sai da lista:** `UserPromptSubmit`, `Stop` ou `SessionEnd` (menos `reason = other`) da sessão — inclusive durante a contagem (o operador já retomou); Cancelar; o envio (com qualquer resultado); 8 dias sem gatilho.
- **Gatilhos** (com o ajuste "Retomar sessões quando a cota voltar" ligado, padrão ligado; desligado, nem registra parada nova): troca de conta do Claude concluída depois da parada; leitura da conta ativa feita depois da parada, sem erro, com 5 h e semana abaixo de 100%; a hora de renovação do texto + 1 min.
- **Freio do laço:** parada da mesma sessão do app até 15 min depois de uma retomada automática não reabre pela leitura de cota (a leitura pode dizer "abaixo de 100%" e a API seguir recusando); só pela troca de conta ou pela hora do texto.
- **Cartão:** "A cota voltou" / "Retomando N sessões em 30 s", contagem a cada segundo, botão Cancelar. A ilha abre. Uma contagem por vez; enquanto envia, não abre outra.
- **Ao fim:** uma vez por sessão do app, em série: lê o fim da transcrição (256 KB) e só manda `A cota voltou. Continue de onde parou.` se o último registro `user`/`assistant` da conversa principal (fora `isSidechain`) ainda for o `assistant` com `isApiErrorMessage` e `error = "rate_limit"`; sem transcrição legível, não manda. Durante o envio o cartão diz "Retomando…"; depois, por 6 s, "Retomei N sessões.", com "; X já seguia(m)" e "; Y sessões sem retomar: abra e mande continuar" quando houver, ou "Sem permissão de Acessibilidade: retome à mão.".
- **Arquivo:** `~/Library/Application Support/Inari/paradas-por-cota.json` (0600), `{"paradas": [...], "retomadas": {"<sessaoDoApp>": "<hora>"}}`; a lista solta do formato antigo ainda é lida; ausente = vazio; torto vai para `paradas-por-cota.json.bak` (substitui um antigo) e a fila começa vazia (INA-F86). A contagem não vai ao disco.
- **Fora:** Codex (nenhum evento de cota acabada medido) e sessões do CLI no terminal.

## Agendar pedido (INA-F57)

Aba "Agendados" na ilha. Decisão em `docs/adr/2026-12-04-agendar-pedido-e-sessao-nova.md`; núcleo em `Agenda.swift` e `SessaoNova.swift`.

- **Pedido:** texto (até 20 000 caracteres, não vazio), destino e quando. Destino: uma das 20 sessões mais recentes não arquivadas do app (`claude-code-sessions/<conta>/<org>/local_<id>.json`, só leitura) ou "sessão nova em" uma das pastas (`originCwd`) dessas sessões. Quando: uma hora (hoje, ou amanhã se já passou, no fuso do Mac) ou "quando a cota renovar".
- **Quando a cota renovar** vira hora fixa ao agendar, lida da conta ativa do Claude: a renovação da janela esgotada (≥ 100%; a mais tardia, se as duas), senão a da janela de 5 h, senão a da semana; + 1 min. Sem renovação lida, a opção fica desligada.
- **Arquivo:** `~/Library/Application Support/Inari/agenda.json` (0600, temporário + `rename`), `{"pedidos": [...]}`; ausente ou torto = vazio. O pedido sai do arquivo antes do envio: nunca vai duas vezes. Se essa gravação falha (disco cheio), o pedido não é enviado e volta à lista para a próxima volta do relógio; ao agendar, a falha de gravação recusa com "Não consegui gravar o pedido"; ao cancelar, o cancelamento é desfeito (INA-F86).
- **Vencimento:** relógio de 5 s e o aviso de que o Mac acordou. Na hora (até 2 min depois) envia e o cartão diz "Pedido agendado enviado a <destino>."; mais tarde, até 12 h, envia e diz o atraso ("com 3 h 20 min de atraso (o Mac dormia ou o Inari estava fechado)"); mais de 12 h depois, não envia ("não foi enviado: passou da hora há mais de 12 h"). O Inari não acorda o Mac.
- **Falha passageira** (`ocupado`, `rascunho`, `naoAchou`): tenta de novo a cada 1 min, até 5 tentativas; depois, cartão "Não consegui enviar o pedido para <destino> (<motivo>)". `semPermissao` e `sessaoInvalida` não tentam de novo.
- **Cartão:** em "Precisa de você", fica até o operador clicar "Ok"; a ilha abre quando chega.
- **Sessão existente:** a peça da F47 (seção acima), sem mudança.
- **Sessão nova:** mesma espera pelo operador e mesma volta à conversa da tela. Abre `claude://code/new?source=desktop_action` sem ativar; por até 8 s espera exatamente uma `AXWebArea` com `AXURL = https://claude.ai/epitaxy` e, dentro dela, um `AXPopUpButton` `Pasta: …` e um `AXTextArea` `Prompt`. Se o seletor não diz `Pasta: <pasta com ~>`, aperta-o e escolhe no menu o `AXMenuItem` cujo título é o nome da pasta (ou `nome ~/pasta/de/cima`, quando o app desambígua), só com exatamente um candidato; nenhum → fecha o menu e `naoAchou`. Confere o seletor com a pasta pedida, o `Prompt` vazio, escreve e aperta `Enviar`. Ambiente, worktree, modelo e permissões ficam como a tela mostra (os da última sessão criada à mão).
- **Trava única:** retomada, agenda e sessão nova passam por uma só trava (`TravaDoClaude`): um robô por vez escrevendo no Claude.
- **Rascunho antes da pasta:** na sessão nova, o `Prompt` é conferido antes de mexer no seletor de pasta (com texto → `rascunho`) e de novo antes de escrever. A tela ainda precisa ser `https://claude.ai/epitaxy`. O menu de pastas só vale com o item `Abrir uma pasta`; o Escape só vai se ele continuar aberto depois do cancelar.
- **Prova de envio da sessão nova:** depois do `Enviar`, por até 6 s, uma tela precisa virar `/epitaxy/local_<uuid>` (sessão que não estava aberta) e nenhuma tela de sessão nova pode ainda ter o texto no `Prompt`; campo vazio sozinho não basta. Sem prova: texto intacto no campo → limpa e `naoAchou`; qualquer outro caso → `semConfirmacao` ("Enviei o pedido para <destino>, mas não consegui confirmar: confira a sessão."), sem nova tentativa.
- **Avisos e envio em curso no disco:** `agenda.json` leva também `avisos` e `emEnvio` (ausentes = vazios). Ao reabrir, cada pedido que estava em envio vira o aviso "Não sei se o pedido para <destino> saiu: o Inari fechou no meio do envio. Confira a sessão."; nunca é reenviado.
- **Arquivo torto:** `agenda.json` que não decodifica é renomeado para `agenda.json.bak` (substitui um antigo) e a agenda começa vazia.
- **Pasta:** a pasta da sessão nova é guardada normalizada (sem barra no fim).
- **Cota esgotada sem hora:** janela com uso ≥ 100 sem renovação futura desliga "Quando a cota renovar" (não cai na janela de 5 h).

## Codex (INA-F41)

O Codex (`codex-cli` 0.167) tem hooks no formato do Claude Code. O Inari grava no `~/.codex/hooks.json` uma cópia fixa do `inari-hook` (`~/Library/Application Support/Inari/hook/inari-hook`), com o argumento `codex`. O `~/.codex/config.toml` (e o `notify` dele) nunca é tocado. Decisão em `docs/adr/2026-12-04-hooks-do-codex.md`.

**`CODEX_HOME`.** O Inari só vê a variável se ela estiver no ambiente do próprio app; aberto pelo Finder ou no login, ele não a herda do shell e usa `~/.codex`. Quem usa `CODEX_HOME` precisa defini-la também para apps (`launchctl setenv`).

**Confiança.** O Codex só roda hook que o operador confiou (`/hooks` no Codex; no app, Ajustes > Hooks), pelo hash da definição. Depois de instalar, a tela de ajustes pede esse passo. O comando aponta para a cópia fixa, não para o `.app`: atualizar ou trocar o build não muda o texto do comando, então a confiança dada uma vez continua valendo. Cada abertura do Inari troca o conteúdo da cópia (troca atômica) quando ela já existe.

Hooks gravados, todos sem matcher, comando `"\"~/Library/Application Support/Inari/hook/inari-hook\" codex"` (caminho absoluto):

| Evento | timeout |
|---|---|
| `PermissionRequest` | 130 |
| `PreToolUse`, `Stop`, `UserPromptSubmit`, `SessionStart`, `PostToolUse` | 5 |
| `Interrupt`, `SessionEnd` | 3 (máximo do Codex) |

O que muda em relação ao Claude (só para envelope `codex`):

| Evento do Codex | Efeito no app |
|---|---|
| `PermissionRequest` | igual ao Claude: cartão "permissão" com Permitir, Negar, Abrir no Codex (sem Sempre permitir: o Codex reserva `updatedPermissions`). No Codex o hook roda **antes** do pedido nativo: o terminal só mostra o pedido depois que o Inari solta o hook (prazo de 115 s ou "Abrir no Codex") |
| `Stop` | fecha pedidos abertos da sessão (como no Claude) e agenda "Esperando você" para **60 s** depois (o Codex não tem `Notification idle_prompt`); com uma pergunta do Codex aberta na sessão, o cartão não aparece (o sinal da raposinha sai igual) |
| `UserPromptSubmit`, `PermissionRequest`, `SessionStart`, `SessionEnd`, `Interrupt` | cancelam o "Esperando você" agendado da sessão |
| `Interrupt` | fecha, sem decisão, os pedidos abertos da sessão |
| `PostToolUse` | tira o pedido solto da sessão (a ferramenta rodou; o Codex não tem `PostToolBatch`). Com `tool_name` `request_user_input*`, cria o cartão "Pergunta" com o `title` e as `options` de cada item de `questions` por inteiro, mesmo na ilha compacta. Abrir no Codex leva à conversa e Dispensar tira o cartão da ilha |
| `UserPromptSubmit`, `SessionEnd`, `Interrupt` | tiram a pergunta do Codex da sessão (a resposta volta ao Codex como mensagem nova) |
| `SessionEnd` | sempre vem com `reason: other` e é fim de verdade: tira avisos e soltos da sessão |

Sem equivalente no Codex: responder a pergunta pela ilha (`AskUserQuestion`), turno que falhou (`StopFailure`), sessão sugerida (`start_session`).

Cartão do Codex: selo "Codex", link `codex://threads/<session_id>` (abre no app ChatGPT/Codex), título da conversa lido de `~/.codex/session_index.jsonl` (`thread_name` da última linha com o `id` da sessão).

## Resumo do turno (INA-F52)

O cartão "Esperando você" (Claude e Codex) mostra, sem chamar modelo:

- **Cabeçalho:** o título da sessão (barra lateral do app ou `thread_name` do Codex); sem ele, `projeto · id curto`.
- **Resumo:** as 2 primeiras frases úteis da última fala, até 240 caracteres, sem markdown (sem `**`, crases, `#`, marcadores de lista; link vira o texto), sem blocos de código e sem tabelas. Frase que só introduz (termina em `:`) não conta, salvo se não houver outra.
- **Destaque:** a última frase da fala, quando termina em `?`, em laranja; não se repete no resumo. Na linha compacta, o destaque toma o lugar do resumo.
- **Ver tudo:** o texto inteiro com markdown só inline (negrito, código, links `http(s)`); tabela vira linhas `a · b`, cerca de código perde as crases. Some quando resumo e destaque já dizem tudo.
- **De onde vem a fala:** no Codex, `last_assistant_message` do `Stop`. No Claude, a última fala em texto do agente principal no fim do transcript (últimos 512 KiB; ignora `isSidechain` e `isMeta`); chegar ao pedido do operador sem fala = o turno só usou ferramentas, e o cartão diz "A sessão terminou o turno.".

## Sessão travada (INA-F51)

Cartão "Sessão travada?" quando uma sessão em turno empaca ou entra em laço. Limites medidos em `docs/medicoes/2026-12-04-sessao-travada.md`; mudam em `LimitesDeTravamento` (`VigiaDeTravamento.swift`).

- **Turno:** começa no `UserPromptSubmit` (zera tudo, inclusive "ignorada") ou em qualquer evento de ferramenta (Inari aberto no meio do turno). Acaba em `Stop`, `StopFailure`, `Notification` `idle_prompt`, `SessionEnd`, `Interrupt` (Codex) e `PostToolUseFailure` com `is_interrupt`.
- **Sem progresso:** nenhum evento da sessão (de qualquer agente) há **10 min**, e nenhuma ferramenta aberta dentro do próprio prazo. Prazo da ferramenta, contado do `PreToolUse`: `timeout`/`timeout_ms`/`wait_for_output_ms` (ms) + 60 s, com o `timeout` do `Bash` limitado a 10 min; `Bash` sem timeout, 120 s + 60 s; `Bash` em fundo e as outras, nenhum. Espera do operador ou declarada não alarma nunca: `AskUserQuestion`, `ExitPlanMode`, `EnterPlanMode`, `start_session`, pedidos de acesso do computer-use, `request_user_input*`; no Codex também `wait`, `wait_agent`, `sleep`. O relógio para com o Mac dormindo. Só vale depois que chegou algum `PreToolUse` da sessão: com os hooks de antes (sem o começo de cada ferramenta), um comando longo pareceria silêncio.
- **Mesma ação:** rodada = lote de ferramentas de um agente (fecha no `PostToolBatch`; no Codex, em cada `PostToolUse`). Cinco rodadas seguidas com o mesmo conjunto de ferramenta + entrada, e as cinco mais recentes começando dentro de **5 min**. Chamadas iguais no mesmo lote não contam.
- **Mesmo erro** (só Claude): cinco rodadas seguidas só com falha (`PostToolUseFailure`) e o mesmo conjunto de `error`; uma rodada com sucesso zera.
- **Prioridade:** mesmo erro > mesma ação > sem progresso. O alarme de laço fica até uma rodada diferente ou o fim do turno; o de silêncio some no próximo evento.
- **Cartão:** cabeçalho com o título da sessão, título "Sessão travada?", corpo numa linha: "Nenhum passo novo há N min.", "Repetiu <ferramenta> com a mesma entrada N vezes seguidas." ou "O mesmo erro N vezes seguidas: <primeira linha do erro, até 80 caracteres>". Botões **Abrir sessão** e **Ignorar**. Ignorar tira o cartão e cala a sessão até o próximo prompt.
- **Não aparece** enquanto a sessão tem permissão ou pergunta aberta (na ilha ou solta no app): ela está esperando o operador.
- **Verificação:** a cada 15 s enquanto houver sessão em turno, e a cada evento.
- **Sessão que sumiu** (INA-F86): turno sem nenhum evento há **60 min**, depois do prazo das ferramentas abertas, acaba (processo morto sem `Stop`/`SessionEnd`): a raposinha deixa de trabalhar por ela e o cartão dela sai. Com espera sem prazo aberta (lista acima), não acaba.

## Modo reunião (INA-F49)

Decisão e alternativas: `docs/adr/2026-12-04-modo-reuniao-so-com-tela-compartilhada.md` (substitui `docs/adr/2026-12-04-sinais-do-modo-reuniao.md`).

- **Entra** (lido a cada 2 s, sem permissão nova) só quando algum app grava ou compartilha a tela: `SLSIsScreenWatcherPresent` do SkyLight (API privada). Câmera e microfone sozinhos não ligam o modo. Compartilhar uma janela só também liga (o sinal não separa janela de tela inteira); compartilhar uma aba do Chrome não foi medido. Se o símbolo faltar numa versão do macOS, o automático fica desligado, o ajuste mostra "indisponível nesta versão do macOS" e só o manual liga.
- **Sai** 10 s depois do último sinal (a espera evita piscar).
- **Manual:** o botão de câmera riscada no topo da ilha liga por 1 h; tocar de novo desliga. Vale mesmo com o automático desligado.
- **Ajuste** `reuniaoAutomatica` (padrão ligado): "Discreta ao compartilhar a tela" na ilha e nas configurações. Desligado, só o manual liga o modo.
- **No modo:** a ilha não abre sozinha (nenhum `pedirParaAbrir`: aviso, lembrete, cota, GitHub, caixa) e não toca som; a pílula mostra só o ponto e o número, sem título; aberta à mão, as abas "Precisa de você" e "Perguntas" mostram o véu "N avisos escondidos" com "Mostrar", que vale até a ilha fechar; a raposinha fica no repouso, sem roteiro, reação nem efeito.
- **Exceção:** pedido de permissão ou pergunta esperando há 5 min ou mais faz o ponto da pílula pulsar a cada 30 s, sem som.
- **Ao sair:** com aviso na tela, a ilha abre uma vez (se "abrir sozinha" estiver ligado), sem som.

## Tocando agora (INA-F53)

Decisão, medições e alternativas: `docs/adr/2026-12-04-tocando-agora-pelo-perl.md`.

- **Leitor:** `/usr/bin/perl -e <ScriptDaMidia.codigo> <caminho absoluto de Contents/Helpers/libInariMidia.dylib>`. O perl carrega a dylib por `DynaLoader` e chama `inari_midia_rodar`, que lê o "tocando agora" do sistema (MediaRemote) a cada 1 s. O filho sai quando o stdin fecha (EOF), isto é, quando o Inari fecha ou desliga o ajuste.
- **Linha no stdout** (JSON, uma por mudança; o tempo andando sozinho não gera linha):
  `{"titulo","artista","album","tocando":bool,"pid":int,"id","duracao"?,"decorrido"?,"instante"?,"capa"?}`
  - Sem título e sem artista = nada tocando.
  - `id` é o `ContentItemIdentifier`; sem ele, `titulo|artista|album`.
  - `instante` (segundos desde 1970) é quando o `decorrido` foi medido; o progresso anda a partir dele enquanto `tocando`.
  - `capa` (JPEG/PNG em base64) vai uma vez por `id`; acima de 1 MB não vai. Linha sem capa herda a da linha anterior de mesmo `id`.
  - Linha que não decodifica é ignorada.
- **Supervisão:** o perl que sai sobe de novo depois de 5 s. Três saídas seguidas sem nenhuma linha válida: o Inari desiste do perl e passa à reserva.
- **Reserva:** as notificações distribuídas `com.apple.Music.playerInfo` e `com.spotify.client.PlaybackStateChanged` (`Player State` Playing/Paused, `Name`, `Artist`, `Album`). Sem capa e sem navegador.
- **Comandos:** `MRMediaRemoteSendCommand` direto do Inari, no tocador que o sistema considera o atual: 2 tocar/pausar, 4 próxima, 5 anterior. Não pede permissão.
- **Spotify Web:** com o app Spotify aberto, a web toca pelo Spotify Connect e o "tocando agora" vem do app (pid do Spotify), com faixa e capa da web; sem o app, vem do navegador (`mediaSession`). Os comandos chegam nos dois casos.
- **Pílula fechada:** o letreiro "Título - Artista" fica à direita, logo antes dos selos e do anel de cota (sem eles, no canto direito), e nunca sob o notch. O espaço reservado é fixo (`MedidasDoLetreiro`); nome curto encosta à direita, nome longo rola nele em laço contínuo, sem pausa nem salto (INA-F61, INA-F63).
- **Histerese:** a raposinha põe o fone tocando e tira 10 s depois da última vez tocando; a faixa pausada fica no cartão por 5 min.
- **Ajuste** `musica` (padrão ligado): "Música tocando" na ilha e "Mostrar a música tocando" nas configurações. Desligado, nenhum perl roda e a ilha não mostra música.
- **Volume:** fora. O do Spotify só sai por AppleScript (permissão de Automação) e a aba do navegador não tem.

## O que desinstalar garante

- Remove só os itens cujo comando, sem aspas, termina em `inari-hook` (`inari-hook-log.sh` não conta). Hook de terceiros no mesmo bloco ou no mesmo evento fica; bloco que ficou vazio some; `hooks` vazio some.
- Não toca em nenhuma outra chave (`statusLine`, `permissions`...).
- Faz backup antes de gravar; se nada mudaria, não grava nem faz backup. Arquivo ausente: desinstalar não cria nada.
- JSON inválido (ou `hooks`/lista de evento com formato inesperado) aborta com erro antes de qualquer gravação; a tela mostra o erro.
- A gravação é por arquivo temporário e troca; segue symlink do `settings.json`.
- Instalar é idempotente: reinstalar troca as entradas do Inari sem duplicar.
- O arquivo é reescrito formatado (chaves ordenadas) na primeira gravação; o backup guarda o original.
