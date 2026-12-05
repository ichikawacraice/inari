# Pedido de controle da tela na ilha (INA-F69) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief do item já fixa a forma (aviso "Pedido esperando no app Claude" que abre a sessão; aprovar pela ilha só se o hook permitir, e não permite).

**Objetivo:** o pedido "Assumir o controle da tela?" do app Claude (`mcp__computer-use__request_full_control`) vira um cartão "Pedido esperando no app Claude" na ilha, que abre a sessão.
**Arquitetura:** o pedido não gera `PermissionRequest` nem `Notification`; só `PreToolUse` antes do diálogo e `PostToolUse` depois do clique (medição abaixo). O `Coordenador` agenda o cartão no `PreToolUse` e o tira no `PostToolUse`/`PostToolUseFailure` da mesma chamada, no `PostToolBatch` do agente, no fim do turno ou no Dispensar. Aprovar pela ilha não existe: o diálogo é do app desktop, fora do sistema de permissões do Claude Code.
**Stack:** Swift 6, SwiftPM, Swift Testing.
**Branch:** `f69-pedido-controle-tela` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter CoordenadorTests` (e as suítes tocadas) + `swift build`

## Medição (05/12/2026, Claude Code no app desktop, modo bypassPermissions)

Duas chamadas reais nos transcripts (`~/.claude/projects/...clever-herschel.../3315232b….jsonl` e `...ina-f29-sem-sombra-fechada.../431e4618….jsonl`):

| Chamada | `PreToolUse` (diálogo aparece) | `PostToolUse` (operador clicou) |
|---|---|---|
| toolu_01Fxjr… | 05/12 11:14:12 | 11:14:55 (+42 s) |
| toolu_01JB8u… | 04/12 23:57:03 | 23:59:30 (+2 min 27 s) |

- Eventos de hook gravados no transcript em volta: só `PreToolUse:mcp__computer-use__request_full_control` e o `PostToolUse` seguinte. Nenhum `PermissionRequest`, nenhum `Notification`.
- Payload do `PreToolUse`: o padrão (`session_id`, `transcript_path`, `cwd`, `permission_mode`, `agent_id` quando subagente, `tool_name = "mcp__computer-use__request_full_control"`, `tool_input = {}`, `tool_use_id`).
- O `inari-hook` está instalado para `PreToolUse` sem matcher em `~/.claude/settings.json`: o evento chega ao Inari e hoje só alimenta a vigia de travamento.
- Não medido: modo de permissão diferente de bypass (se um `PermissionRequest` vem antes, o cartão de permissão existente já aparece; o diálogo do app vem depois dele).

## Restrições globais
- Textos da interface em PT-BR e inglês (`tr(pt, en)`); identificadores em português sem acento.
- Nada de Xcode: `swift build` e `swift test`.

## Foco de revisão
- Chamada já aprovada na sessão ("Permitir para esta sessão") volta na hora: o cartão não pode piscar → espera curta antes de mostrar; `PostToolUse` dentro da espera cancela.
- Duas chamadas seguidas na mesma sessão: o `PostToolUse` da primeira não pode apagar o cartão da segunda → casar por `tool_use_id`.
- Subagente: `PostToolBatch` do agente principal não fecha o cartão de um subagente → casar por `agent_id`.
- Codex: não se aplica (ferramenta só do app Claude); cartão só para `produto == .claude`.

## Decisões assumidas
- Espera de 2 s antes do cartão, *assumida, a confirmar*. Custo se errada: um pedido respondido em menos de 2 s não aparece (aceitável: o operador já respondeu).
- Só `request_full_control`; `request_access` fica fora (fora do escopo do item), *assumida, a confirmar*.
- Ações: Abrir no Claude (não decide; o cartão fica até o clique no app) e Dispensar.

### Tarefa 1: cartão "Pedido esperando no app Claude"

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/Pendencia.swift` (tipo `.pedidoNoApp`, constante `ferramentaControleDaTela`)
- Mudar: `Sources/InariNucleo/Coordenador.swift` (agendar, cancelar, fechar; `esperaAtePedidoNoApp`)
- Mudar: `Sources/InariNucleo/ModeloDeCartao.swift`, `TituloDaPilula.swift`, `Reacao.swift`
- Mudar: `docs/contratos.md`
- Teste: `Tests/InariNucleoTests/CoordenadorTests.swift`, `ModeloDeCartaoTests.swift`

**Interfaces:**
- Produz: `Pendencia.Tipo.pedidoNoApp`; `Coordenador.init(..., esperaAtePedidoNoApp: Duration = .seconds(2))`.

- [ ] **Passo 1: testes que falham** — `PreToolUse` de `request_full_control` cria `.pedidoNoApp` depois da espera; `PostToolUse` com o mesmo `tool_use_id` tira; `PostToolUse` antes da espera impede o cartão; `Stop` tira; Codex não cria. Cartão: título "Pedido esperando no app Claude", ações `[.abrirNoClaude, .dispensar]`.
- [ ] **Passo 2: ver falhar** — `swift test --filter CoordenadorTests` → erro de compilação (`pedidoNoApp`).
- [ ] **Passo 3: implementar.**
- [ ] **Passo 4: ver passar** — `swift test` + `swift build` → verde.
- [ ] **Passo 5: commit** — `fix: pedido de controle da tela vira cartão na ilha (INA-F69)`

## Ondas
Onda 1: Tarefa 1
