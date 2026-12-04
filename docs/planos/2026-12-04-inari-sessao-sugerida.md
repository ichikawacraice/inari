# Sessão sugerida vira cartão na ilha (INA-F13) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief fixa o cartão, a ação e o que fica fora; a medição abaixo fixa os gatilhos.

**Objetivo:** quando uma sessão propõe outra (`mcp__ccd_session__start_session` com `initiation` `offer` ou `own_initiative`), a ilha mostra o cartão "Sessão sugerida" com o título da proposta e "Abrir sessão".
**Arquitetura:** dois hooks novos sem espera (`PreToolUse` e `PostToolUse` com matcher nas ferramentas de sessão) chegam ao `Coordenador`, que cria/fecha uma `Pendencia` do tipo novo `.sessaoSugerida`. O Inari não cria a sessão: "Abrir sessão" leva à sessão que propôs.
**Stack:** Swift 6, SwiftPM, swift-testing.
**Branch:** `f13-sessao-sugerida` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Medição (transcrições reais, 04/12)

- `own_initiative`: a chamada volta na hora; `tool_response` traz texto `Proposed "<título>" (task_id: task_3452b36a). …`. A proposta espera até 7 dias.
- `offer`: a chamada **bloqueia** até o operador escolher; a resposta (`The user chose "New session" …`) só chega depois. Logo o `PostToolUse` dela é tarde: o cartão nasce no `PreToolUse`.
- Hook de terceiros que recusa no `PreToolUse` (ex.: `modelo-da-dona`) impede a chamada: não há `PostToolUse`, mas o lote termina (`PostToolBatch`).
- Segunda chamada com `proposal_id` (brief do `offer`, ou início de proposta `own_initiative`) não tem `initiation`.

## Regras do cartão

| Origem | Nasce | Sai |
|---|---|---|
| `offer` | `PreToolUse` de `start_session` com `initiation == "offer"` | `PostToolBatch` da mesma sessão e agente; `Stop`/`StopFailure`; `UserPromptSubmit`; `SessionEnd` (exceto `other`); Dispensar |
| `own_initiative` | `PostToolUse` de `start_session` com `initiation == "own_initiative"` e `task_[0-9a-f]+` na resposta | `PostToolUse` de `dismiss_task` com `tool_input.task_id` igual; `PostToolUse` de `start_session` com `tool_input.proposal_id` igual; `UserPromptSubmit` da sessão; `SessionEnd` (exceto `other`); Dispensar |

Cartão: cabeçalho = título da sessão de origem (como os outros); título `Sessão sugerida`; corpo = `tool_input.title`; ações `[.abrirNoClaude, .dispensar]` (Abrir sessão vira o botão cheio). Pílula: `Sessão sugerida · <título da proposta>`.

## Restrições globais
- Textos da interface em PT-BR; identificadores em português sem acento.
- Nada exige Xcode.
- O hook nunca escreve em stdout para esses eventos (`saidaDoHook` devolve `nil` porque `esperaResposta` é falso).

## Foco de revisão
- Duas entradas `PreToolUse` (AskUserQuestion e start_session): reinstalar não pode apagar uma ao gravar a outra; instalar duas vezes = uma.
- Instalação antiga (9 eventos) continua funcionando; `estaInstalado` passa a dizer "não instalado" até o operador clicar Instalar, que troca as entradas do Inari sem tocar nas de terceiros.
- `start_session` com `user_asked` ou sem `initiation` não cria cartão.
- Resposta de `own_initiative` recusada (sem `task_`) não cria cartão.
- Mesma proposta recebida duas vezes não duplica (chave: sessão + `task_id`).

## Decisões assumidas
- *Assumida, a confirmar:* `UserPromptSubmit` na sessão de origem tira o cartão `own_initiative` (o operador voltou à sessão e vê o cartão nativo lá). Custo se errado: o cartão some antes de o operador clicar; ele ainda está no app.
- *Assumida, a confirmar:* clicar "Criar sessão" no app não gera evento na sessão de origem; o cartão `own_initiative` sai pelos sinais acima ou Dispensar.

### Tarefa 1: núcleo — evento, pendência, coordenador, cartão e pílula

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/EventoDeHook.swift`, `Sources/InariNucleo/Pendencia.swift`, `Sources/InariNucleo/Coordenador.swift`, `Sources/InariNucleo/ModeloDeCartao.swift`, `Sources/InariNucleo/TituloDaPilula.swift`
- Teste: `Tests/InariNucleoTests/CoordenadorTests.swift`, `Tests/InariNucleoTests/ModeloDeCartaoTests.swift`, `Tests/InariNucleoTests/TituloDaPilulaTests.swift`, `Tests/InariNucleoTests/EventoDeHookTests.swift`

**Interfaces:**
- Produz: `EventoDeHook.resposta: ValorJSON?` (`tool_response`); `Pendencia.Tipo.sessaoSugerida`; `func propostaDeSessao(_ e: EventoDeHook) -> PropostaDeSessao?` com `struct PropostaDeSessao { titulo: String; tarefa: String? }` (`tarefa` = `task_…`, nil no `offer`).

- [ ] Testes que falham (Coordenador): `offerNoPreToolUseViraSessaoSugerida`, `ownInitiativeNoPostToolUseViraSessaoSugerida`, `userAskedNaoViraCartao`, `ownInitiativeRecusadaNaoViraCartao`, `offerSaiNoPostToolBatch`, `ownInitiativeNaoSaiNoPostToolBatch`, `ownInitiativeSaiNoDismissTask`, `ownInitiativeSaiQuandoAPropostaComeca`, `sessaoSugeridaSaiNoUserPromptSubmit`, `mesmaPropostaNaoDuplica`. Cartão: título `Sessão sugerida`, corpo = título da proposta, ações `[.abrirNoClaude, .dispensar]`. Pílula: `Sessão sugerida · <título>`. Evento: decodifica `tool_response`.
- [ ] Ver falhar: `swift test --filter "CoordenadorTests|ModeloDeCartaoTests|TituloDaPilulaTests|EventoDeHookTests"`.
- [ ] Implementar pelas regras da tabela; `task_id` achado por regex `task_[0-9a-f]+` em qualquer texto de `resposta`.
- [ ] Ver passar + `swift build`.

### Tarefa 2: instalador, tela de hooks e contrato

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/InstaladorDeHooks.swift`, `Sources/Inari/Configuracoes/Hooks.swift`, `docs/contratos.md`
- Teste: `Tests/InariNucleoTests/InstaladorDeHooksTests.swift`

- [ ] Testes que falham: `duasEntradasDoMesmoEventoConvivem` (após instalar, `PreToolUse` tem os blocos `AskUserQuestion` e `mcp__ccd_session__start_session` com o comando do Inari; reinstalar é idempotente); `instalacaoAntigaNaoContaComoInstalada` (9 eventos antigos → `estaInstalado == false`; instalar mantém terceiros e grava os 11).
- [ ] Implementar: eventos novos `PreToolUse` matcher `mcp__ccd_session__start_session` (5 s) e `PostToolUse` matcher `mcp__ccd_session__start_session|mcp__ccd_session__dismiss_task` (5 s); `comHooks` limpa as entradas do Inari uma vez por nome de evento e depois acrescenta todas. `Evento: Hashable`; a `HooksView` usa `id: \.self`.
- [ ] `docs/contratos.md`: linhas dos dois eventos novos e o campo `tool_response`.
- [ ] Ver passar + `swift build`.

## Ondas
Onda 1: Tarefas 1, 2

### Tarefa 3 (pedido do operador, 04/12): permissão do `start_session` legível

**Risco:** não · **Arquivos:** `Sources/InariNucleo/ModeloDeCartao.swift`, `Tests/InariNucleoTests/ModeloDeCartaoTests.swift`

O cartão de permissão de `mcp__ccd_session__start_session` mostra `Iniciar sessão` e `Permitir que o Claude inicie a sessão "<title>"?` + `Modelo: <model> · esforço <effort>` (sem `model`: `modelo padrão`); o JSON fica só no "Ver tudo". Mais um `case` na regra por ferramenta (`tituloECorpo`), que já é onde cada ferramenta ganha a sua frase.

## Andamento
- Tarefa 1: feita (onda 1, commit d0b5871, `swift test --filter "Coordenador|ModeloDeCartao|TituloDaPilula|EventoDeHook|InstaladorDeHooks"` → 94 passaram)
- Tarefa 2: feita (onda 1, commit 9ebacc6, mesma rodada)
- Tarefa 3: feita (feita pela coordenadora, `swift test --filter ModeloDeCartaoTests` → 15 passaram)
- Decisão: `dismiss_task` e `proposal_id` só fecham cartão da mesma sessão — a proposta pertence à sessão que a fez — custo se errado: cartão fica até Dispensar ou voltar à sessão.
