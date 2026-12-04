# Inari com o Codex (INA-F41) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief fixa o escopo (mesmas funções do Claude, produto no cartão, `notify` intocado); as escolhas de desenho estão na tabela de paridade e em "Decisões assumidas".

**Objetivo:** o Inari recebe do Codex (`codex-cli`) os mesmos avisos que recebe do Claude Code (pedido de aprovação, fim de turno / "esperando você", sessões), com o produto identificado em cada cartão.
**Arquitetura:** o Codex 0.167 tem hooks no formato do Claude Code (`~/.codex/hooks.json`). O Inari grava lá o mesmo `inari-hook`, com o argumento `codex`; o hook marca o envelope com o produto, e o coordenador aplica as poucas regras que diferem (o Codex não tem `Notification`, `StopFailure` nem `PostToolBatch`). O `notify` do `config.toml` não é tocado.
**Stack:** Swift 6, SwiftPM, macOS 15+, swift-testing.
**Branch:** `ina-f41-codex` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## O que o Codex oferece (medido em 04/12/2026)

Medição em `~/Library/Application Support/Claude/side-session-notes/local_32a216cd-…/INA-F41-medicao-codex.md`. Resumo:

- `codex features list` → `hooks stable true`. Arquivo `~/.codex/hooks.json` (não existe hoje), mesmo formato do `settings.json` do Claude.
- Eventos: SessionStart, UserPromptSubmit, PreToolUse, PermissionRequest, PostToolUse, Pre/PostCompact, Subagent Start/Stop, Stop, Interrupt, SessionEnd, Pre/PostModelRequest. **Sem** Notification, StopFailure, PostToolBatch.
- Payload igual ao do Claude nos campos que o Inari lê (`session_id`, `cwd`, `tool_name`, `tool_input`, `last_assistant_message`, `reason`, `source`), mais `turn_id` e `model`.
- `PermissionRequest`: mesma saída do Claude (`hookSpecificOutput.decision.behavior allow|deny`, `message`). Diferença: o Codex roda o hook **antes** de mostrar o pedido no terminal; sem decisão do hook, mostra o pedido nativo. Não roda em paralelo como no Claude.
- **Confiança:** hook novo só roda depois que o operador confia nele (`/hooks` no Codex; no app, Ajustes > Hooks). Confiança pelo hash da definição: o comando gravado tem de ser estável.
- O Codex herda o ambiente de quem o abriu: dentro de uma sessão do Claude, o hook do Codex vê `CLAUDE_CODE_HOST_SESSION_ID`. O produto vem por argumento, nunca do ambiente.
- Deep link do app ChatGPT/Codex: `codex://threads/<session_id>`. Títulos: `~/.codex/session_index.jsonl` (`{"id","thread_name","updated_at"}`, uma linha por renomeação).

## Tabela de paridade

| Função no Claude | Evento do Claude | Com o Codex | Como |
|---|---|---|---|
| Pedido de aprovação (Permitir/Negar) | `PermissionRequest` | **Sim** | mesmo evento e mesma saída. Provado no app do Codex em "Default permissions" (18:50 SP): Permitir e Negar valeram. Em "Acesso total" (`approval_policy never`) o Codex não pede aprovação e não há `PermissionRequest`; no terminal, `codex -a on-request -s workspace-write`. Antes do pedido vem um `PostToolUse` com a tentativa barrada pelo sandbox |
| Pedido decidido no app fecha o cartão | `PostToolBatch` | **Sim, por outro caminho** | o pedido nativo só aparece depois que o Inari solta o hook (prazo ou "Abrir no Codex"); o cartão solto sai por `PostToolUse`, `Stop`, `Interrupt`, `UserPromptSubmit` ou `SessionEnd` da sessão |
| "Esperando você" (sessão parada) | `Notification` `idle_prompt` (~60 s depois do fim do turno) | **Emulado** | `Stop` do Codex agenda o cartão para 60 s depois; `UserPromptSubmit`, `PermissionRequest`, `SessionStart`, `SessionEnd` ou `Interrupt` da sessão cancelam |
| Fim de turno (sem cartão, raposinha "respondeu") | `Stop` | **Sim** | mesmo evento |
| Turno falhou | `StopFailure` | **Não tem** | o Codex não avisa falha de turno por hook; o turno que falha termina em `Stop` e vira "Esperando você" |
| Turno interrompido fecha pedidos | Esc derruba o hook | **Sim** | evento `Interrupt` fecha os pedidos da sessão |
| Pergunta ao operador (Responder) | `PreToolUse` `AskUserQuestion` + `updatedInput` | **Em parte** | medido no app 0.173: o Codex pergunta com `request_user_input_async`, que chega só no `PostToolUse` (já aceita, com `questions[].title` e `options`). Vira cartão "Pergunta" com o texto e as opções, mas só se responde no app (Abrir no Codex, Dispensar). A resposta volta como mensagem nova: o `UserPromptSubmit` da sessão tira o cartão, como `SessionEnd` e `Interrupt`. Com a pergunta aberta, a parada da sessão não vira "Esperando você" |
| Sessão começou / terminou (raposinha) | `SessionStart` / `SessionEnd` | **Sim** | `SessionEnd` do Codex vem sempre com `reason: other` e quer dizer fim de verdade (fechou, arquivou, 30 min ociosa sem cliente) |
| Sessão sugerida (`start_session`) | `PreToolUse`/`PostToolUse` de `mcp__ccd_session__*` | **Não tem** | ferramenta do app Claude; o Codex não propõe sessões |
| Título da sessão no cabeçalho | arquivo do app Claude | **Sim** | `thread_name` do `session_index.jsonl` |
| Abrir no app | `claude://…/epitaxy/<local_…>` | **Sim** | `codex://threads/<session_id>`; sem link, ativa o ChatGPT |
| Produto no cartão | — | **Novo, nos dois** | selo "Claude"/"Codex" no cartão |

## Restrições globais

- Não tocar em `~/.codex/config.toml` (o `notify` é de outro programa). O Inari só grava `~/.codex/hooks.json` (`$CODEX_HOME/hooks.json` quando a variável existe), com backup `hooks.json.bak-inari-AAAAMMDD-HHMMSS`.
- Não tocar nos arquivos da INA-F40 (`LojaDeContas.swift`, `LojaDoCodex.swift`, `AutenticacaoDoCodex.swift`, `ApresentacaoDeContas.swift`, `TrocaSugerida.swift`, `ContasView.swift`), nem em `Caminhos.swift` (INA-F38).
- Textos da interface em PT-BR; identificadores em português sem acento.
- Envelope continua compatível: `produto` ausente = Claude (hook antigo instalado continua funcionando).

## Foco de revisão

- Hook do Codex rodando dentro de uma sessão do Claude: o cartão tem de sair como Codex, com link `codex://`, nunca para a sessão do Claude (teste na Tarefa 1).
- `hooks.json` do operador com hooks de terceiros: instalar e remover preservam o resto (teste na Tarefa 4).
- "Esperando você" do Codex não pode aparecer se o operador já mandou outro prompt antes dos 60 s (teste na Tarefa 2).
- Pedido do Codex solto ("Abrir no Codex"): o cartão sai quando a ferramenta roda (`PostToolUse`) (teste na Tarefa 2).
- Claude sem mudança de comportamento: suítes existentes de `Coordenador`, `ModeloDeCartao` e `InstaladorDeHooks` seguem verdes.

## Decisões assumidas

- *Assumida, a confirmar:* "Esperando você" do Codex 60 s depois do `Stop`, para imitar o `idle_prompt` do Claude (o operador não quer cartão a cada fim de turno). Custo se errado: trocar uma constante.
- *Assumida, a confirmar:* o Inari não grava a confiança dos hooks no Codex; a tela pede ao operador para confiar em `/hooks`. Gravar sozinho seria contornar uma proteção do Codex.
- *Assumida, a confirmar:* `enum Produto` igual ao da INA-F40, num arquivo próprio (`Produto.swift`); quem mergear depois apaga a cópia duplicada.

---

### Tarefa 1: produto no envelope, na pendência e no hook

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/Produto.swift`
- Mudar: `Sources/InariNucleo/EventoDeHook.swift`, `Sources/InariNucleo/Pendencia.swift`, `Sources/InariNucleo/Coordenador.swift` (só `criar`), `Sources/inari-hook/main.swift`
- Teste: `Tests/InariNucleoTests/EventoDeHookTests.swift`

**Interfaces:**
- Produz: `public enum Produto: String, Sendable, Codable, CaseIterable { case claude, codex; public var nome: String }` ("Claude"/"Codex"), idêntico ao da INA-F40.
- Produz: `Envelope.produto: Produto?` (init com `produto: Produto? = nil`; ausente no JSON = `nil`); `Envelope.produtoEfetivo: Produto` (`produto ?? .claude`).
- Produz: `Pendencia.produto: Produto` (init com `produto: Produto = .claude`); `Coordenador.criar` passa `envelope.produtoEfetivo`.
- Produz: `public func envelopeDoHook(evento: EventoDeHook, argumentos: [String], ambiente: [String: String], id: UUID) -> Envelope` — `argumentos.dropFirst().first == "codex"` → `produto .codex`, `sessaoDoApp nil`; senão `produto nil`, `sessaoDoApp = ambiente["CLAUDE_CODE_HOST_SESSION_ID"]`. O `main.swift` passa a usá-la.

- [x] **Passo 1: testes que falham** — `envelopeSemProdutoEhClaude`: decodifica o JSON de envelope do `docs/contratos.md` → `produto == nil`, `produtoEfetivo == .claude`. `hookDoCodexIgnoraSessaoDoClaude`: `envelopeDoHook(argumentos: ["inari-hook","codex"], ambiente: ["CLAUDE_CODE_HOST_SESSION_ID":"local_x"])` → `produto == .codex`, `sessaoDoApp == nil`. `hookSemArgumentoEhClaude`: mesmo ambiente sem argumento → `sessaoDoApp == "local_x"`, `produto == nil`. `payloadDoCodexDecodifica`: o JSON do `Stop` medido (com `turn_id`, `model`, `stop_hook_active`) decodifica com `ultimaMensagem` preenchida.
- [x] **Passo 2: ver falhar** — `swift test --filter EventoDeHookTests` → FAIL, `envelopeDoHook` não existe.
- [x] **Passo 3: implementar** conforme Interfaces.
- [x] **Passo 4: ver passar** — `swift test --filter EventoDeHookTests` + `swift build` → PASS.
- [x] **Passo 5: commit** — `feat: envelope e pendência sabem o produto, Claude ou Codex (INA-F41)`

### Tarefa 2: regras do Codex no coordenador

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Mudar: `Sources/InariNucleo/Coordenador.swift`
- Teste: `Tests/InariNucleoTests/CoordenadorTests.swift`

**Interfaces:**
- Consome: `Envelope.produtoEfetivo`, `Pendencia.produto`.
- Produz: `Coordenador.init(esperaMaxima:, esperaAteParada: Duration = Coordenador.esperaAteParadaPadrao, agora:)`, `public static let esperaAteParadaPadrao: Duration = .seconds(60)`.

Regras, só para envelope `.codex` (Claude não muda):
1. `Stop`: além do que já faz, agenda `marcarParada` da sessão para `esperaAteParada` depois (uma tarefa por sessão; a nova substitui a anterior). Ao disparar, cria a `sessaoParada` com o envelope do `Stop` e emite `.ficouParada`.
2. `UserPromptSubmit`, `PermissionRequest`, `SessionStart`, `SessionEnd`, `Interrupt` da sessão cancelam a parada agendada.
3. `Interrupt`: fecha (sem decisão) os pedidos que esperam resposta da sessão, como o `Stop`.
4. `PostToolUse`: remove os pedidos soltos (`soltoNoApp`) da sessão.
5. `SessionEnd`: remove avisos, soltos e emite `.sessaoTerminou`, mesmo com `reason: other`.

- [x] **Passo 1: testes que falham** (`esperaAteParada` curta; esperar pela lista via `observar()`, nunca por sleep fixo):
  - `codexStopViraParadaDepoisDaEspera`: `Stop` codex com `last_assistant_message` → aparece 1 `sessaoParada` com `produto == .codex`.
  - `codexPromptAntesDaEsperaCancelaParada`: `Stop` e logo `UserPromptSubmit` da mesma sessão; depois um `Stop` codex de outra sessão (controle) → quando a parada de controle aparece, a primeira sessão não tem `sessaoParada`.
  - `claudeStopSegueSemCartao`: `Stop` sem produto; depois um `Notification idle_prompt` de controle de outra sessão → só a de controle tem cartão.
  - `codexInterruptFechaPedido`: `PermissionRequest` codex pendente (tarefa solta) + `Interrupt` → `receber` do pedido devolve `.semDecisao` e a lista fica vazia.
  - `codexPostToolUseTiraPedidoSolto`: `PermissionRequest` codex, `soltar(id)`, `PostToolUse` codex da sessão → lista vazia.
  - `codexSessionEndOtherLimpa`: parada codex criada, `SessionEnd` codex `reason: other` → lista vazia.
- [x] **Passo 2: ver falhar** — `swift test --filter CoordenadorTests` → FAIL nos novos.
- [x] **Passo 3: implementar** as cinco regras; `[String: Task<Void, Never>]` de paradas agendadas por sessão.
- [x] **Passo 4: ver passar** — `swift test --filter CoordenadorTests` + `swift build` → PASS, antigos incluídos.
- [x] **Passo 5: commit** — `feat: coordenador trata Stop, Interrupt e fim de sessão do Codex (INA-F41)`

### Tarefa 3: cartão com produto, link e título do Codex

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Criar: `Sources/InariNucleo/IntegracaoComCodex.swift`
- Mudar: `Sources/InariNucleo/ModeloDeCartao.swift`
- Teste: `Tests/InariNucleoTests/ModeloDeCartaoTests.swift`, `Tests/InariNucleoTests/TituloDaSessaoTests.swift`

**Interfaces:**
- Produz em `IntegracaoComCodex.swift`: `public enum PastaDoCodex { public static func raiz(ambiente: [String: String] = ProcessInfo.processInfo.environment) -> URL }` (`CODEX_HOME` ou `~/.codex`), `public static var hooks: URL` (`raiz()/hooks.json`), `public static var indiceDeSessoes: URL` (`raiz()/session_index.jsonl`); `public func tituloDaSessaoDoCodex(_ id: String, indice: URL) -> String?` (última linha com `id` igual e `thread_name` não vazio; arquivo ausente ou linha inválida = ignorada).
- Produz em `ModeloDeCartao.swift`: `ModeloDeCartao.produto: Produto` (padrão `.claude`); `public func linkDaSessao(de p: Pendencia) -> URL?` (codex → `codex://threads/<p.sessao>`; claude → `linkDaSessao(p.sessaoDoApp)`); `cartao(de:)` preenche `produto`, usa `linkDaSessao(de:)` e a nota solta vira `"Esperando você no app do \(p.produto.nome)"`.

- [x] **Passo 1: testes que falham** — `cartaoDoCodexTemLinkEProduto`: pendência codex de permissão, sessão `"019e1c44-aaaa"` → `produto == .codex`, `link == URL("codex://threads/019e1c44-aaaa")`, cabeçalho `"projeto · 019e1c"`. `cartaoSoltoDoCodexDizCodex`: `soltoNoApp` → `nota == "Esperando você no app do Codex"`. `cartaoDoClaudeSegueIgual`: pendência sem produto → `produto == .claude`, link `claude://…`. `tituloDoCodexPegaAUltimaLinha`: índice temporário com duas linhas do mesmo id ("A", depois "B") e uma linha quebrada → `"B"`; id ausente → `nil`.
- [x] **Passo 2: ver falhar** — `swift test --filter ModeloDeCartaoTests` e `--filter TituloDaSessaoTests` → FAIL.
- [x] **Passo 3: implementar** conforme Interfaces.
- [x] **Passo 4: ver passar** — os dois filtros + `swift build` → PASS.
- [x] **Passo 5: commit** — `feat: cartão do Codex com selo, link codex:// e título da conversa (INA-F41)`

### Tarefa 4: instalador de hooks do Codex

**Risco:** não (grava arquivo do operador, mas com backup e a mesma lógica já provada do Claude)
**Depende de:** Tarefa 1
**Arquivos:**
- Mudar: `Sources/InariNucleo/InstaladorDeHooks.swift`
- Teste: `Tests/InariNucleoTests/InstaladorDeHooksTests.swift`

**Interfaces:**
- Produz: `InstaladorDeHooks.init(caminhoDoHook: String, produto: Produto = .claude)`; `public static func eventosGravados(para produto: Produto) -> [Evento]` (o `eventosGravados` atual continua = `.claude`).
- Eventos do Codex, nesta ordem: `PermissionRequest` 130 · `Stop` 5 · `Interrupt` 3 · `UserPromptSubmit` 5 · `SessionStart` 5 · `SessionEnd` 3 · `PostToolUse` 5 (todos sem matcher).
- Comando do Codex: `"\"<caminho>\" codex"`; o do Claude continua `"\"<caminho>\""`. `itemEhDoInari` já reconhece os dois (primeiro termo termina em `inari-hook`).

- [x] **Passo 1: testes que falham** — `codexInstalaSeteEventosComArgumento`: `comHooks(nil)` → as 7 chaves, cada uma com `command == "\"/x/inari-hook\" codex"` e o timeout da lista. `codexPreservaHooksDeTerceiros`: `hooks.json` com um `Stop` de outro programa → instalar mantém os dois; `semHooks` deixa só o de terceiros. `codexEstaInstaladoSoComArgumento`: arquivo com o hook do Claude (sem argumento) nos mesmos eventos → `estaInstalado == false` para o instalador do Codex.
- [x] **Passo 2: ver falhar** — `swift test --filter InstaladorDeHooksTests` → FAIL.
- [x] **Passo 3: implementar**.
- [x] **Passo 4: ver passar** — mesmo filtro + `swift build` → PASS.
- [x] **Passo 5: commit** — `feat: instala e remove os hooks do Inari no hooks.json do Codex (INA-F41)`

### Tarefa 5: telas

**Risco:** não
**Depende de:** Tarefas 3 e 4
**Arquivos:**
- Mudar: `Sources/Inari/Configuracoes/Hooks.swift`, `Sources/Inari/Configuracoes/SecaoGeral.swift`, `Sources/Inari/Telas/CartaoView.swift`, `Sources/Inari/Telas/TitulosDeSessao.swift`, `Sources/Inari/ModeloDoApp.swift` (só as chamadas de link e `abrirNoClaude`)

**Interfaces:**
- Consome: `InstaladorDeHooks(caminhoDoHook:produto:)`, `eventosGravados(para:)`, `PastaDoCodex.hooks`, `PastaDoCodex.indiceDeSessoes`, `tituloDaSessaoDoCodex`, `linkDaSessao(de:)`, `ModeloDeCartao.produto`.

- [x] **Passo 1:** `HooksView(produto: Produto)`: título "Hooks do Claude Code" / "Hooks do Codex", arquivo `~/.claude/settings.json` / `~/.codex/hooks.json`, mensagens de erro com o nome do arquivo certo. No Codex, depois de instalado: "Falta um passo no Codex: abra o Codex, digite /hooks e confie nos hooks do Inari (no app: Ajustes > Hooks). Sem isso o Codex não os roda." `SecaoGeral` mostra as duas (`HooksView(produto: .claude)` e `.codex`).
- [x] **Passo 2:** `CartaoView`: selo pequeno com `m.produto.nome` no cabeçalho (cartão normal e linha compacta); rótulo do `.abrirNoClaude` = `"Abrir no \(m.produto.nome)"`. `TitulosDeSessao.titulo(de p: Pendencia)`: codex → `tituloDaSessaoDoCodex(p.sessao, indice: PastaDoCodex.indiceDeSessoes)`; claude → o de hoje.
- [x] **Passo 3:** `ModeloDoApp`: troca `linkDaSessao(p.sessaoDoApp)` por `linkDaSessao(de: p)`; `abrirNoClaude(_:)` recebe o produto e, sem link, ativa o app certo (Codex: `localizedName == "ChatGPT"` ou `"Codex"`).
- [x] **Passo 4:** `swift build` + `swift test --filter ModeloDeCartaoTests` → PASS.
- [x] **Passo 5: commit** — `feat: ajustes instalam os hooks do Codex e o cartão mostra o produto (INA-F41)`

### Tarefa 6: docs, prova real

**Risco:** não
**Depende de:** Tarefas 1–5
**Arquivos:**
- Mudar: `docs/contratos.md` (seção "Codex": eventos, regras, o que grava)
- Criar: `docs/adr/2026-12-04-hooks-do-codex.md`

- [x] **Passo 1:** contratos + ADR (hooks.json em vez de `notify`; produto por argumento; confiança pelo operador; "esperando você" emulado).
- [x] **Passo 2:** gate: `swift test` + `swift build` + `scripts/montar-app.sh`.
- [x] **Passo 3: prova real** — abrir o build, instalar os hooks do Codex; operador confia em `/hooks` e roda o roteiro de prova (repassado pela orquestradora): pedido de aprovação chega na ilha e Permitir/Negar valem; "Esperando você" aparece ~60 s depois do fim do turno; pergunta do `request_user_input` (medir se gera algum evento).
- [ ] **Passo 4:** `scripts/voltar-para-develop.sh`.

## Ondas

- Onda 1: Tarefa 1
- Onda 2: Tarefas 2, 3, 4
- Onda 3: Tarefa 5
- Onda 4: Tarefa 6

## Andamento

- Tarefa 1: feita (onda 1, commit 6abc8a7, `swift test --filter EventoDeHookTests` → 14/14)
- Decisão: `Produto.swift` copiado byte a byte do da INA-F40 (commit 12e82b9) — conflito trivial no merge — custo se errado: um conflito de uma linha.
- Tarefa 2: feita (onda 2, commit f5dde8b, `swift test --filter CoordenadorTests` → 62/62)
- Decisão: `Interrupt` e as regras novas de `PostToolUse`/`SessionEnd` só valem para o Codex — o Claude não muda — custo se errado: nenhum no Claude.
- Tarefa 3: feita (onda 2, commit b97d6e2, `ModeloDeCartaoTests|TituloDaSessaoTests` → verde)
- Tarefa 4: feita (onda 2, commit fe9277d, `InstaladorDeHooksTests` → 26/26)
- Onda 2 conferida: filtros das quatro suítes → 127/127, `swift build` → ok.
- Tarefa 5: feita (onda 3, commit 66a6331, `swift build` → 0 avisos, `ModeloDeCartaoTests` → 28/28)
- Tarefa 6, passos 1–2: ADR e contrato (commit d4ee356); gate `swift test` → 648/648, `swift build` ok, `scripts/montar-app.sh` ok. Prova real com o operador em curso (roteiro repassado pela orquestradora às 18:14).
- Decisão: hooks do Codex apontam para a cópia fixa `~/Library/Application Support/Inari/hook/inari-hook` (pedido da orquestradora) — a confiança vale pelo texto do comando, então atualizar o Inari não pede nova confiança — custo se errado: o Codex passar a guardar o hash do binário e pedir confiança a cada atualização.
- Revisão (orquestracao:revisor): corrigidos o teste `claudeStopSegueSemCartao` que não media (Crítico), o id curto do Codex que repetia em toda sessão de ~4,6 h (UUIDv7: agora os 6 últimos), e faltavam testes de `SessionEnd` cancelando a parada e de `Stop` repetido. Cada um conferido por sabotagem (o teste falha sem a regra). Também, por serem parte do que a tarefa pedia: título do Codex na pílula, aviso de confiança neutro (o Inari não sabe se a confiança foi dada), limitação do `CODEX_HOME` no contrato.
- Tarefa 6, passo 3: prova real no app do Codex (INA-Q57, 18:40–18:55 SP), medida no registro do hook: o app roda o `~/.codex/hooks.json`; "Esperando você" chegou à ilha; em "Default permissions", `PermissionRequest` com saída `allow` (18:50:51), `deny` "Negado pelo operador no Inari" (18:50:59) e um terceiro solto pela ilha e aprovado no app; a pergunta A/B chegou só no `PostToolUse` de `request_user_input_async`, com o conteúdo completo.
- Decisão: cartão "Pergunta" do Codex, só de lembrete (tipo `pergunta` com o evento `PostToolUse`, que não espera resposta) — o hook não tem como responder e o operador queria ver a pergunta na ilha — custo se errado: um cartão a mais até a resposta no app ou Dispensar.
- Teste `codexStopRepetidoDisparaUmaVez` falhava 1 em 6 (dois relógios de 20 ms sem ordem garantida): o `Stop` de `s2` agora sai depois do sinal de `s1`; 12/12 seguidas.
- Menor (adiado): `Interrupt` não manda sinal à raposinha (o Claude tem o mesmo); "Abrir no Codex" sem app que atenda `codex://` não faz nada; prazo menor que 115 s só para o Codex depende do que a prova medir.
