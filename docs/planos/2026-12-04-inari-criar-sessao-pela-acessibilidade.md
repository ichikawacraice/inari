# Criar sessão pelo Inari, pela Acessibilidade (INA-F19) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief (INA-Q33 aprovada) fixa os botões, o recuo sem permissão e o "nunca clica em outra coisa"; a medição abaixo fixa como achar o botão.

**Objetivo:** o cartão "Sessão sugerida" de proposta `own_initiative` ganha **Criar sessão**, **Fazer aqui** e **Descartar**, que apertam o botão do cartão nativo no app do Claude pela Acessibilidade do macOS.
**Arquitetura:** o núcleo ganha as ações novas e uma função pura que, dada a lista de filhos do grupo "N tarefas sugeridas", acha o índice do botão do cartão pelo título exato da proposta. O app (`Sources/Inari/ApertadorDoClaude.swift`) abre a sessão pelo deep link, lê a árvore AX do Claude (`com.anthropic.claudefordesktop`) até achar o grupo (prazo 4 s), converte os filhos para o tipo do núcleo e dá `AXPress` só quando há exatamente um alvo. Sem permissão de Acessibilidade, o cartão é o de hoje ("Abrir sessão" + Dispensar).
**Stack:** Swift 6, SwiftPM, swift-testing, ApplicationServices (AXUIElement).
**Branch:** `f19-criar-sessao-ax` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Medição (laudo da etapa 1, 04/12 11:28–11:40 SP; `side-session-notes/…/INA-F19-laudo-etapa1.md`)

- Ligar a árvore web do Electron: `AXUIElementSetAttributeValue(app, "AXManualAccessibility", true)`. A 1ª leitura leva ~3 s; depois, ~0,2 s.
- Grupo: `AXGroup` com título `1 tarefa sugerida` ou `N tarefas sugeridas` (regex `^\d+ tarefas? sugeridas?$`). Filhos diretos, em ordem, por cartão pendente: `AXPopUpButton` título = título da proposta → `AXButton` `Descartar sugestão <título>` → `AXPopUpButton` `Opções` → `AXButton` `Fazer aqui` → `AXButton` `Criar sessão`. Com 2+ cartões há também `AXButton` `Iniciar todas` e `AXStaticText`s. Cartão resolvido não tem botões (vira `AXStaticText` + `Descartada`/`Abrir sessão …`).
- O cartão só existe na árvore com a sessão de origem aberta; pelo deep link aparece em 0,68 s.
- `AXPress` no X e em "Criar sessão" funcionou com o Claude atrás do Finder: o Claude não veio para a frente e a janela não se moveu.
- Conversa longa é virtualizada: cartão de turno antigo não está na árvore → "não achei".

## Restrições globais
- Textos da interface em PT-BR; identificadores em português sem acento.
- Nada exige Xcode.
- Nunca mover, redimensionar nem levantar janela do Claude (sem `AXRaise`, sem `kAXPosition`): só `AXPress` no botão achado.
- Zero ou 2+ alvos = não aperta nada.

## Foco de revisão
- Dois cartões pendentes com o mesmo título → nenhum clique, recuo "abri a sessão" (teste `tituloRepetidoNaoAcha`).
- Cartão já resolvido no app (sem botões) → não acha (teste `cartaoResolvidoNaoAcha`).
- "Fazer aqui" de um cartão não pode ser o de outro cartão do mesmo grupo (teste `achaOBotaoDoCartaoCerto`).
- Proposta `offer` (sem `task_`) continua só com "Abrir sessão" + Dispensar (teste `ofertaNaoGanhaBotoesDoApp`).
- Sem permissão de Acessibilidade, o cartão `own_initiative` é o de hoje (teste `semAcessibilidadeFicaComoHoje`).

## Decisões assumidas
- *Assumida, a confirmar:* só `own_initiative` ganha os botões; o cartão nativo do `offer` não foi medido. Custo: `offer` continua pedindo o clique no app.
- *Assumida, a confirmar:* "Descartar" do Inari aperta o X do app (descarta a proposta de verdade); sem permissão, "Dispensar" só tira o cartão do Inari, como hoje.
- *Assumida, a confirmar:* o teclado da ilha continua como hoje para este cartão (Enter = abrir sessão): `TecladoDaIlha` monta o cartão sem saber da permissão. Custo: Enter não cria a sessão.
- *Assumida, a confirmar:* o pedido de permissão aparece uma vez, no primeiro cartão `own_initiative` sem permissão (`AjustesDoInari.pediuAcessibilidade`), como alerta do Inari em PT-BR com "Abrir Ajustes do Sistema" / "Agora não"; depois, só pela linha nova em Ajustes › Geral.
- *Assumida, a confirmar:* só os textos PT-BR do app (medidos). App em outro idioma → não acha → recuo.
- Achado sem conserto aqui: `scripts/montar-app.sh` assina ad hoc; a permissão de Acessibilidade pode cair a cada build novo (a medir na prova).

### Tarefa 1: núcleo — ações, cartão e localizador

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/ModeloDeCartao.swift`, `Sources/InariNucleo/Interacao.swift`, `Sources/InariNucleo/AjustesDoInari.swift`
- Criar: `Sources/InariNucleo/CartaoDoApp.swift`
- Teste: `Tests/InariNucleoTests/ModeloDeCartaoTests.swift`, `Tests/InariNucleoTests/CartaoDoAppTests.swift`, `Tests/InariNucleoTests/AjustesDoInariTests.swift`

**Interfaces:**
- Produz:
  - `Acao` ganha `.criarSessao, .fazerAqui, .descartarSugestao`.
  - `cartao(de p: Pendencia, tituloDaSessao: String? = nil, apertaNoClaude: Bool = false) -> ModeloDeCartao`: `.sessaoSugerida` com `apertaNoClaude && propostaDeSessao(p.evento)?.tarefa != nil` → acoes `[.criarSessao, .fazerAqui, .descartarSugestao, .abrirNoClaude]`; senão `[.abrirNoClaude, .dispensar]` (hoje).
  - `decisao(para:em:)`: as três novas → `.semDecisao`.
  - `Desfecho`: `.criarSessao` "Sessão criada", `.fazerAqui` "Feito aqui", `.descartarSugestao` "Descartada"; `Desfecho.naoAchouNoApp` (static) com rótulo "Não achei o botão; abri a sessão".
  - Em `CartaoDoApp.swift`: `public struct NoDoApp: Sendable, Equatable { public var papel: String; public var titulo: String }`; `public enum BotaoDoApp: Sendable { case criarSessao, fazerAqui, descartar }` com `init?(_ acao: Acao)`; `public let tituloDoGrupoDeSugestoes = #"^\d+ tarefas? sugeridas?$"#`; `public func localizarBotao(_ botao: BotaoDoApp, titulo: String, em filhos: [NoDoApp]) -> Int?`.
  - `AjustesDoInari.pediuAcessibilidade: Bool = false` (chave nova no Codable, ausente = `false`).

Regra de `localizarBotao`: percorre `filhos`; `AXPopUpButton` com título ≠ `Opções` abre um cartão (está "dentro" se título == `titulo`); dentro, `AXButton` com título `Criar sessão` / `Fazer aqui` / `Descartar sugestão \(titulo)` é alvo. Devolve o índice se há exatamente 1 alvo; senão `nil`.

- [ ] **Passo 1: testes que falham** —
  - `CartaoDoAppTests` (filhos copiados da medição, com 2 cartões `A` e `B` e o `Iniciar todas`): `achaOBotaoDoCartaoCerto` (`.fazerAqui` de `B` = índice do 2º "Fazer aqui"; `.criarSessao` de `A` = índice do 1º "Criar sessão"; `.descartar` de `A` = índice de `Descartar sugestão A`); `tituloRepetidoNaoAcha` (dois cartões `A` → `nil`); `cartaoResolvidoNaoAcha` (`A` só como `AXStaticText` + "Descartada" → `nil`); `tituloQueNaoExisteNaoAcha`; `regexDoGrupo` (casa "1 tarefa sugerida" e "3 tarefas sugeridas", não casa "Tarefa sugerida").
  - `ModeloDeCartaoTests`: `ownInitiativeComAcessibilidadeGanhaBotoesDoApp` (acoes `[.criarSessao, .fazerAqui, .descartarSugestao, .abrirNoClaude]`); `semAcessibilidadeFicaComoHoje` (`[.abrirNoClaude, .dispensar]`); `ofertaNaoGanhaBotoesDoApp` (evento `PreToolUse` sem `task_` na resposta, `apertaNoClaude: true` → `[.abrirNoClaude, .dispensar]`). Montar o evento `own_initiative` como em `CoordenadorTests` (resposta com `Proposed "<t>" (task_id: task_ab12)`).
  - `AjustesDoInariTests`: `pediuAcessibilidadeAusenteEhFalso`, e ida e volta com `true`.
- [ ] **Passo 2: ver falhar** — `swift test --filter "CartaoDoAppTests|ModeloDeCartaoTests|AjustesDoInariTests"` → não compila (símbolos novos).
- [ ] **Passo 3: implementar** — os switches exaustivos que quebrarem no app (`CartaoView.rotulo`) recebem os rótulos "Criar sessão", "Fazer aqui", "Descartar" já nesta tarefa, para o `swift build` passar.
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build` → todos passam, 0 erros.
- [ ] **Passo 5: commit** — `feat: núcleo do cartão de sessão sugerida com botões do app (INA-F19)`.

### Tarefa 2: app — apertador, fluxo do clique, permissão

**Risco:** não (lê e aperta botão de outro app com a permissão que o operador concede; não toca segredo)
**Depende de:** Tarefa 1
**Arquivos:**
- Criar: `Sources/Inari/ApertadorDoClaude.swift`
- Mudar: `Sources/Inari/ModeloDoApp.swift`, `Sources/Inari/Telas/CartaoView.swift`, `Sources/Inari/Configuracoes/SecaoGeral.swift`, `docs/contratos.md`, `README.md`

**Interfaces:**
- Consome: tudo o que a Tarefa 1 produz.
- Produz:
  - `enum ResultadoDoAperto: Sendable { case apertou, naoAchou, semPermissao }`.
  - `enum ApertadorDoClaude { static var temPermissao: Bool; static func pedirPermissao(); static func apertar(_ botao: BotaoDoApp, titulo: String, prazo: Duration = .seconds(4)) async -> ResultadoDoAperto }`.
  - `ModeloDoApp.apertaNoClaude: Bool` (observável; relido ao abrir a ilha e a cada cartão novo).

- [ ] **Passo 1: `ApertadorDoClaude`** — `temPermissao` = `AXIsProcessTrusted()`; `pedirPermissao()` = `AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt: true])`. `apertar` roda fora do main actor (`Task.detached`): acha o pid por `NSRunningApplication.runningApplications(withBundleIdentifier: "com.anthropic.claudefordesktop")`; liga `AXManualAccessibility`; a cada 150 ms até o prazo: varre as janelas (profundidade ≤ 80) atrás de `AXGroup` cujo título casa `tituloDoGrupoDeSugestoes`; para cada grupo, filhos → `[NoDoApp]` (papel + título) → `localizarBotao`; somando todos os grupos, exatamente 1 alvo → `AXUIElementPerformAction(alvo, kAXPressAction)` e `.apertou`; prazo esgotado → `.naoAchou`. Nada de `AXRaise`, foco ou posição.
- [ ] **Passo 2: `ModeloDoApp.agir`** — para `.criarSessao/.fazerAqui/.descartarSugestao`: sem permissão → age como `.abrirNoClaude` e marca o desfecho `naoAchouNoApp`; com permissão → abre o deep link (`abrirNoClaude(linkDaSessao(p.sessaoDoApp))`), `await ApertadorDoClaude.apertar(...)` com o título de `propostaDeSessao(p.evento)`; `.apertou` → `caixa.decidido(p.id, Desfecho(acao))`; `.naoAchou`/`.semPermissao` → `caixa.decidido(p.id, .naoAchouNoApp)`; nos dois casos `agendarLimpeza()` e `coordenador.decidir(p.id, .semDecisao)`. Primeiro cartão `own_initiative` sem permissão e `!ajustes.pediuAcessibilidade`: `NSAlert` "Criar sessões pelo Inari" / "Para apertar Criar sessão, Fazer aqui e Descartar no app do Claude, o Inari precisa da permissão de Acessibilidade. Sem ela, o cartão só abre a sessão." / botões "Abrir Ajustes do Sistema" (→ `pedirPermissao()`) e "Agora não"; grava `pediuAcessibilidade = true` nos dois.
- [ ] **Passo 3: `CartaoView`** — monta o cartão com `apertaNoClaude: modelo.apertaNoClaude`; a ordem dos botões sai da regra que já existe (1ª ação cheia, demais contorno, "Abrir sessão" em texto à direita).
- [ ] **Passo 4: Ajustes › Geral** — linha "Botões do app do Claude": "Permitido" ou botão "Permitir na Acessibilidade" (`pedirPermissao()`), com a legenda "Deixa o cartão de sessão sugerida criar a sessão, fazer aqui ou descartar sem abrir o app."
- [ ] **Passo 5: docs** — `docs/contratos.md`: seção curta "Botões do app do Claude (Acessibilidade)" com a estrutura medida e a regra "exatamente 1 alvo". `README.md`: uma linha sobre a permissão.
- [ ] **Passo 6: ver passar** — `swift test --filter "CartaoDoAppTests|ModeloDeCartaoTests|AjustesDoInariTests|TecladoDaIlhaTests"` + `swift build` → passam, 0 erros.
- [ ] **Passo 7: commit** — `feat: cartão de sessão sugerida aperta Criar sessão, Fazer aqui e Descartar no app (INA-F19)`.

### Tarefa 3: prova real (coordenadora)

**Risco:** não
**Depende de:** Tarefa 2
- [ ] `scripts/montar-app.sh`, abrir o Inari novo, conceder a Acessibilidade, propor um cartão `own_initiative` de teste e apertar "Criar sessão" no Inari; conferir a sessão criada por `list_sessions` e a janela do Claude parada. Repetir com "Descartar" e "Fazer aqui". Registrar se a permissão sobrevive a um segundo `montar-app.sh`.

## Ondas
Onda 1: Tarefa 1
Onda 2: Tarefa 2
Onda 3: Tarefa 3

## Andamento

- Tarefa 1 (núcleo): feita, commit 942d106, 35 testes do núcleo verdes.
- Tarefa 2 (app): feita, commit 1933d5e, 43 testes verdes. Ajuste na conferência: o alerta de permissão saiu de dentro do `didSet` de `pendencias` e roda num `Task { @MainActor in … }`.
- Autorrevisão: limpa (233 linhas de código, sem auth/dinheiro/migração; sem revisor).
- Tarefa 3 (prova real), 04/12 SP, com o build da branch:
  - Bloqueio achado: a máquina tinha os 9 hooks antigos, sem os de `start_session` da INA-F13, então nenhum cartão "Sessão sugerida" chegava ao Inari. O operador reinstalou os hooks pelas Configurações (INA-Q36) e concedeu a Acessibilidade.
  - **Criar sessão** (prova 4): o operador clicou no Inari; a sessão nasceu e respondeu.
  - **Descartar sugestão** (prova 7) e **Fazer aqui** (prova 8), com os dois cartões abertos ao mesmo tempo: o cartão da prova 7 foi descartado no app do Claude e a tarefa da prova 8 chegou à sessão dona como "Faça esta tarefa aqui". O operador confirmou que a janela do Claude não se mexeu.
  - Atrito observado (fora do escopo): o cartão de permissão do `start_session` bloqueia a tela antes do cartão de sessão sugerida; na primeira tentativa o operador clicou Permitir e depois Criar nos dois.
