# Sessão sugerida num clique só (INA-F20) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — a INA-Q37 (operador) fixa o comportamento: um clique no Inari aprova o `start_session` `own_initiative` e aperta o botão escolhido no app.

**Objetivo:** no pedido de permissão (`PermissionRequest`) de `start_session` com `initiation: own_initiative`, o Inari mostra direto o cartão "Sessão sugerida"; Criar sessão / Fazer aqui aprovam o pedido e, quando chega o `PostToolUse` com o `task_…`, apertam o botão no app (caminho da F19); Descartar nega o pedido.
**Arquitetura:** o `Coordenador` ganha `encomendar(_ id:, _ botao:) -> Bool`: com o hook ainda vivo, solta-o com `.permitir` e troca, **no mesmo lugar e com o mesmo id**, a pendência de permissão por uma `.sessaoSugerida` com `encomenda = botao`. O `PostToolUse` da mesma sessão e do mesmo título troca o evento dessa pendência (agora com `task_…`) em vez de criar outro cartão. O `ModeloDoApp`, ao ver pendência com encomenda e `task_…`, chama o `apertarNoApp` da F19 uma vez por id. Um cartão só, do clique ao desfecho.
**Stack:** Swift 6, SwiftPM, swift-testing.
**Branch:** `f20-sessao-num-clique` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter "CoordenadorTests|ModeloDeCartaoTests|InteracaoTests"` + `swift build`

## Restrições globais
- Textos da interface em PT-BR; identificadores em português sem acento.
- `offer` e `user_asked`: sem mudança.
- Sem permissão de Acessibilidade (`apertaNoClaude == false`), o cartão de permissão é o de hoje (Permitir / Negar / Abrir no Claude).
- Nunca mover, redimensionar nem levantar janela do Claude (só o que a F19 já faz).

## Foco de revisão
- Clique depois que o hook expirou (cartão solto): nada é aprovado e nada é apertado → `encomendar` devolve `false` (teste `encomendaDepoisDeSoltoNaoAprova`).
- `PostToolUse` da proposta encomendada não pode virar um segundo cartão (teste `postToolUseDaEncomendaNaoDuplica`).
- `PostToolUse` sem `task_…` (recusado) ou fim do turno sem `PostToolUse`: o cartão encomendado sai, sem aperto (testes `encomendaRecusadaSai`, `encomendaSemPostToolUseSaiNoStop`).
- Cartão encomendado mostra só a nota, sem botões — não dá para clicar duas vezes (teste `encomendadoNaoTemBotoes`).
- `offer` em `PermissionRequest` continua cartão de permissão comum (teste `permissaoDeOfferFicaComoHoje`).

## Decisões assumidas
- *Assumida, a confirmar:* **Descartar nega o pedido** (`deny` com mensagem "O operador descartou esta sugestão de sessão no Inari; não a proponha de novo."). Nenhum cartão nasce no app e o agente sabe que foi recusado. Alternativa (aprovar e apertar o X) gasta Acessibilidade e o deep link para chegar ao mesmo lugar; custo se errado: o app mostra a ferramenta negada na conversa em vez do cartão "Descartada".
- *Assumida, a confirmar:* a encomenda se casa pelo par (sessão, título da proposta); dois pedidos `own_initiative` com o mesmo título na mesma sessão ao mesmo tempo casam com o mais antigo.
- *Assumida, a confirmar:* "Abrir no Claude" no cartão novo solta o hook como hoje (o app pede o Permitir lá).
- *Assumida, a confirmar:* o teclado da ilha segue montando o cartão sem saber da permissão (Enter = Permitir, que leva ao caminho de dois cliques da F19).

### Tarefa 1: núcleo — encomenda no coordenador e cartão

**Risco:** sim — muda a resposta a pedido de permissão
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/Pendencia.swift`, `Sources/InariNucleo/Coordenador.swift`, `Sources/InariNucleo/ModeloDeCartao.swift`, `Sources/InariNucleo/Interacao.swift`, `Sources/InariNucleo/CartaoDoApp.swift`
- Teste: `Tests/InariNucleoTests/CoordenadorTests.swift`, `Tests/InariNucleoTests/ModeloDeCartaoTests.swift`, `Tests/InariNucleoTests/InteracaoTests.swift`

**Interfaces — produz:**
- `Pendencia.encomenda: BotaoDoApp?` (padrão `nil`); `BotaoDoApp: Equatable`.
- `public func pedidoDeSessaoPropria(_ e: EventoDeHook) -> String?`: título quando `e` é `PermissionRequest` de `start_session` com `initiation == "own_initiative"`; senão `nil`.
- `public func tituloDaProposta(_ p: Pendencia) -> String?`: `propostaDeSessao(p.evento)?.titulo ?? pedidoDeSessaoPropria(p.evento)`.
- `Coordenador.encomendar(_ id: UUID, _ botao: BotaoDoApp) -> Bool`.
- `cartao(de:apertaNoClaude:)`:
  - `.permissao` com `pedidoDeSessaoPropria != nil`, `apertaNoClaude`, `!soltoNoApp` → título "Sessão sugerida", corpo = título da proposta, ações `[.criarSessao, .fazerAqui, .descartarSugestao, .abrirNoClaude]`.
  - `.sessaoSugerida` com `encomenda != nil` → ações `[]`, nota `Aprovado; apertando "Criar sessão" no app…` / `"Fazer aqui"`.
- `decisao(para: .descartarSugestao, em: p)` com `p.tipo == .permissao` → `.negar(mensagem: mensagemDeDescarte)`.

- [ ] Testes que falham (nomes do Foco de revisão + `encomendaAprovaETrocaNoLugar`, `postToolUseDaEncomendaTrazATarefa`, `permissaoPropriaComAcessibilidadeViraSessaoSugerida`, `descartarNaPermissaoNega`).
- [ ] Ver falhar; implementar; ver passar + `swift build`.

### Tarefa 2: app — clique e aperto

**Risco:** sim (mesma razão)
**Depende de:** Tarefa 1
**Arquivos:** Mudar `Sources/Inari/ModeloDoApp.swift`, `docs/contratos.md`.

- [ ] `agir`: pendência `.permissao` + `.criarSessao`/`.fazerAqui` → `coordenador.encomendar(p.id, botao)`; `false` → nada (o cartão já é o solto). `.descartarSugestao` em `.permissao` → caminho comum (`decisao` → negar, desfecho "Descartada").
- [ ] `pendencias.didSet`: para cada pendência com `encomenda` e `propostaDeSessao(p.evento)?.tarefa != nil` ainda não apertada (`apertando: Set<UUID>`), `apertarNoApp(botao, acao:, em:)`.
- [ ] `docs/contratos.md`: linha nova na tabela de eventos e na seção de botões do app.
- [ ] `swift build` + testes afetados.

### Tarefa 3: prova real (coordenadora)
- [ ] `scripts/montar-app.sh`, matar o Inari, abrir o novo, propor três `own_initiative` e clicar uma vez cada (Criar sessão, Fazer aqui, Descartar); conferir sessão criada (`list_sessions`), tarefa feita aqui, nenhum cartão no app ao descartar, janela do Claude parada; devolver os hooks ao checkout principal (armadilha INA-F6).

## Ondas
Onda 1: Tarefa 1 · Onda 2: Tarefa 2 · Onda 3: Tarefa 3

## Andamento
- Tarefas 1 e 2 (núcleo e app): feitas no commit 095c2ad. Gate verde: 496 testes, `swift build` e `scripts/montar-app.sh`.
- Tarefa 3 (prova real), 04/12 em SP, com o build da branch copiado para `build/Inari.app` do checkout principal (os hooks continuam apontando para lá):
  - Bloqueio: cada build com assinatura ad hoc perde a Acessibilidade. A chave seguia ligada em Ajustes, mas presa ao build antigo, e o cartão caía no formato de dois cliques. Resolvido com `tccutil reset Accessibility dev.ichikawa.inari` (INA-Q40) e nova concessão pelo Inari (INA-Q41). A correção definitiva é a INA-F21.
  - **Criar sessão** (12:18): o operador deu um clique no Inari e a sessão `local_701f446b…` nasceu e respondeu "ok prova 1".
  - **Fazer aqui** (12:20): o operador deu um clique e a tarefa chegou à sessão dona como "Faça esta tarefa aqui". A 1ª tentativa caiu porque o Inari foi reaberto por fora às 12:19:28, no meio do pedido.
  - **Descartar** (12:21): o operador deu um clique e o `start_session` voltou negado com "O operador descartou esta sugestão de sessão no Inari; não a proponha de novo." Nenhum cartão nasceu no app.
