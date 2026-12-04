# INA-F11 · Permissão decidida no app do Claude some do Inari — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — bug com pedido fechado no brief (cartão some quando o app decide); a forma do conserto segue da causa medida abaixo.

**Objetivo:** o cartão de permissão (ou pergunta) sai do Inari quando o pedido é resolvido no próprio app do Claude.
**Arquitetura:** o Claude Code não avisa o hook quando a decisão vem do app; o `Coordenador` passa a fechar o pedido pelos eventos que vêm depois dele (`PostToolBatch` da mesma sessão e agente; `Stop`/`StopFailure` da sessão). O instalador grava o `PostToolBatch`.

**Mudança durante a execução:** a primeira versão casava `PostToolUse`/`PostToolUseFailure` pela entrada. A medição ponta a ponta mostrou Negar em 2,12 s (só o `Stop` chegava) e achou o `PostToolBatch` (+0,14 s depois de Negar, traz o lote inteiro). Ficou só ele: um processo por lote em vez de um por ferramenta e sem casamento aproximado. As decisões sobre casamento por entrada abaixo deixaram de valer.
**Stack:** Swift 6, SwiftPM, swift-testing.
**Branch:** `f11-permissao-decidida-no-app` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter CoordenadorTests` / `--filter InstaladorDeHooksTests` + `swift build`

## Causa medida (orquestracao:depurar, 04/12)

Medido com o binário do Claude Code 2.1.335 em modo host (o mesmo protocolo `stream-json` + `can_use_tool` do app), hooks numa pasta isolada (`--setting-sources project`), sonda registrando horários:

| Caso | O hook `PermissionRequest` morre? | Primeiro evento depois da decisão |
|---|---|---|
| Permitir | **não** (vivo até o host encerrar) | `PostToolUse` da mesma ferramenta e entrada, +1,4 s (ferramenta instantânea); com `sleep 10`, só +12 s |
| Negar | **não** | `Stop`, +2,2 s (nenhum `PermissionDenied` nem `PostToolUseFailure`) |
| Interromper | **sim**, +0,27 s (EOF; já tira o cartão hoje) | — |

No código do Claude Code: o hook roda em paralelo com o pedido no app e recebe o sinal de aborto do **turno** (`toolUseContext.abortController.signal`); decidir no app não aborta o turno, só interromper aborta. O `PermissionRequest` não traz `tool_use_id`; traz `tool_name`, `tool_input`, `agent_id` (subagente). Não existe evento "permissão concedida" (lista de eventos conferida). A transcrição também não registra nada entre a decisão e o `tool_result`.

Consequência hoje: Permitir ou Negar no app deixa o cartão no Inari até 115 s (prazo do `Coordenador`).

## Restrições globais
- Textos da interface em PT-BR; identificadores em português sem acento.
- Não tocar em `ModeloDeCartao.swift`, `JanelaDaIlha.swift`, `CaixaDeCartoes.swift` (outros itens).

## Foco de revisão
- Dois pedidos da mesma ferramenta em sessões diferentes: o `PostToolUse` de uma não fecha o da outra.
- `PostToolUse` de outra ferramenta (rodando em paralelo) não fecha o pedido pendente.
- `UserPromptSubmit` e `SessionEnd` continuam sem fechar permissão (teste existente `permissaoNaoSaiPorUserPromptNemSessionEnd`).
- Cartões de aviso (`sessaoParada`, `turnoFalhou`) não mudam com `Stop`.

## Decisões assumidas
- *Assumida, a confirmar:* com ferramenta demorada (build, `sleep`), Permitir no app só tira o cartão quando a ferramenta termina — não há sinal antes no Claude Code. Custo se errado: cartão visível alguns segundos/minutos a mais; o clique nele não faz nada (o pedido já foi resolvido; o Claude Code ignora a resposta tardia).
- *Assumida, a confirmar:* casamento por `sessao` + `agente` + `ferramenta` + `entrada` iguais; se nenhum pendente casar pela entrada e houver **um só** pendente daquela sessão/agente/ferramenta, fecha esse (cobre `updatedInput` alterado). Custo se errado: em duas chamadas paralelas da mesma ferramenta, um cartão sai antes da hora e o operador decide no app.
- *Assumida, a confirmar:* `Stop`/`StopFailure` fecham todos os pedidos (`permissao`, `pergunta`) da sessão: o turno acabou, nada mais espera.
- Quem já tem os hooks instalados precisa clicar em "Instalar hooks" de novo (a tela de ajustes passa a mostrar "não instalado" porque faltam os eventos novos).

### Tarefa 1: Coordenador fecha pedido resolvido no app

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/EventoDeHook.swift` (campo `agente: String?` ← `agent_id`)
- Mudar: `Sources/InariNucleo/Coordenador.swift` (`aplicarSemEspera`)
- Teste: `Tests/InariNucleoTests/CoordenadorTests.swift`

- [ ] **Passo 1: testes que falham** — `permitirNoAppFechaPeloPostToolUse` (pendente Bash `{"command":"touch a"}` em s1; `PostToolUse` igual em s1 → `receber` do pedido devolve `.semDecisao` e lista vazia); `postToolUseDeOutraSessaoOuFerramentaNaoFecha`; `postToolUseFailureTambemFecha`; `entradaDiferenteComUmSoPendenteFecha`; `stopFechaPedidosDaSessao` (pedido em s1 e s2; `Stop` s1 → só s2 fica); `stopNaoMexeEmAvisos`.
- [ ] **Passo 2: ver falhar** — `swift test --filter CoordenadorTests` → FAIL nos novos.
- [ ] **Passo 3: implementar** em `aplicarSemEspera`: `PostToolUse`/`PostToolUseFailure` → `fecharResolvido(envelope)`; `Stop`/`StopFailure` → também fecham pedidos da sessão via `encerrar(id, com: .semDecisao)`.
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build`.

### Tarefa 2: instalador grava PostToolUse e PostToolUseFailure

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Mudar: `Sources/InariNucleo/InstaladorDeHooks.swift` (`eventos`, timeout 5, sem matcher)
- Teste: `Tests/InariNucleoTests/InstaladorDeHooksTests.swift` (lista `Self.eventos`)

- [ ] **Passo 1–4:** atualizar a lista esperada, ver falhar, acrescentar os dois eventos, ver passar.

### Tarefa 3: prova medida

- Mesmo arnês da causa (`claude` 2.1.335 em modo host, pasta isolada) apontando para um `inari-hook` + `Coordenador` de teste em socket próprio, sem abrir um segundo Inari: mede o tempo entre decisão e saída do cartão para Permitir, Negar e interromper.
- Prova com clique no app: do operador (passo a passo na pergunta).

## Ondas
Onda 1: Tarefa 1 · Onda 2: Tarefa 2 · Onda 3: Tarefa 3
