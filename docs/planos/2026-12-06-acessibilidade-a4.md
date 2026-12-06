# Auditoria A4 · acessibilidade (INA-F89) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o relatório A4 do Codex e o brief da orquestradora decidem o escopo (corrigir A4-01 a A4-05 e menores baratos).

**Objetivo:** corrigir os achados importantes A4-01 a A4-05 da auditoria do Codex (`docs/auditorias/2026-12-06-acessibilidade.md`, comitado pela INA-F86) e os menores baratos (A4-06 voz, A4-07 Lojinha, A4-09, A4-10).
**Arquitetura:** regra pura no `InariNucleo` com teste (teclado com controle em foco; texto do anúncio de chegada); o resto são modificadores de acessibilidade nas vistas, sem teste unitário (conferência no app montado).
**Stack:** Swift 6, SwiftUI + AppKit, macOS 15.
**Branch:** `f89-acessibilidade` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Conferência dos achados (no código de 2c3ce6d)

- **A4-01 confirmado.** `JanelaDaIlha.teclaDaIlha` só deixa passar quando o first responder é `NSText`. Medido num app de prova (`swiftc`, macOS 26): com um elemento SwiftUI focado pelo teclado, o first responder é um `KeyViewProxy` interno, não `NSText`; sem foco, é a própria janela. Logo, com navegação por teclado ligada e um botão em foco, Enter permitia e Esc negava o cartão do topo.
- **A4-02 confirmado em parte.** Os atalhos da pílula são `onTapGesture` + traço `.isButton`, sem ação de acessibilidade explícita. Caminho de teclado já existe: o atalho global abre a ilha com foco, e as abas são `Button` (Tab chega nelas com navegação por teclado). Falta a ação explícita para o VoiceOver.
- **A4-03 confirmado.** `ModeloDoApp.pendencias.didSet` abre a ilha sem foco e toca o som; nenhum anúncio ao VoiceOver.
- **A4-04 confirmado.** `IdDoToque` (RaposinhaView) só tem `toque` e `quieta`; a mola de `passoDaVista` (linha ~201) ignora Reduzir movimento.
- **A4-05 confirmado.** As opções do cartão de pergunta não publicam `isSelected`.
- Menores: A4-06 (voz da cota no limite), A4-07 (só o "tirar da lista" da Lojinha), A4-09, A4-10 entram; A4-08 (escala de texto) e A4-11 (contraste de contornos) mudam o visual e ficam como próximo.

## Restrições globais
- Textos novos pelo `tr("pt", "en")` (catálogo em `Idioma.swift`); a INA-F90 mexe nos textos em paralelo: só textos novos, sem mexer em textos existentes além dos rótulos de A4-06/A4-10.
- Não tocar `GuardaRoupa.swift`, `Roteiro.swift` (INA-F85).
- Identificadores em português sem acento.

## Foco de revisão
- Sem navegação por teclado (o comum), Enter/Esc continuam decidindo o cartão do topo como antes → conferir no app montado.
- Com um botão em foco, Enter vai para o botão e Esc só fecha a ilha (nunca nega) → teste na Tarefa 1.
- Campo de texto em foco: Enter/Esc continuam do campo → teste na Tarefa 1 (mesmo caso "controle com foco").
- Modo reunião não anuncia nada → teste na Tarefa 2.
- Anúncio não expõe o conteúdo do pedido (comando, pasta) → teste na Tarefa 2.

## Decisões assumidas
- *Assumida, a confirmar:* com controle em foco, Esc fecha a ilha (gesto inofensivo) em vez de chegar ao controle; Enter chega ao controle. Custo se errado: Esc deixa de limpar foco dentro da ilha. Exceção: campo de texto (`NSText`) recebe Esc como hoje.
- *Assumida, a confirmar:* "sem controle em foco" = first responder nulo, a janela ou o `contentView` (o hospedeiro). Qualquer outro responder conta como controle. Custo se errado: se algum clique de mouse deixar outro responder, Enter/Esc param de decidir até a ilha fechar — conferido no app.
- *Assumida, a confirmar:* o anúncio diz só o tipo ("Inari: pedido de permissão", "Inari: pergunta do Claude", ou "Inari: N pedidos esperando"), nunca o conteúdo; chegadas a menos de 3 s do último anúncio não anunciam de novo.
- A4-02 por `.accessibilityAction`, sem trocar os gestos por `Button`: troca de componente mexe em toque e layout da pílula sem ganho para o VoiceOver.

### Tarefa 1: Enter/Esc respeitam o controle em foco (A4-01)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/TecladoDaIlha.swift`
- Mudar: `Sources/Inari/Ilha/JanelaDaIlha.swift` (bloco `// MARK: - Teclado`)
- Teste: `Tests/InariNucleoTests/TecladoDaIlhaTests.swift`

**Interfaces:**
- Produz: `GestoDoTeclado.repassar`; `gesto(para: TeclaDaIlha, em: CartaoDoTopo?, controleComFoco: Bool = false) -> GestoDoTeclado`.

- [ ] **Passo 1: teste que falha** — `controleComFocoNaoDecide`: para `t = .pendencia(id, acoes: [.permitir, .negar, .abrirNoClaude])`, `gesto(para: .enter, em: t, controleComFoco: true) == .repassar` e `gesto(para: .esc, em: t, controleComFoco: true) == .fecharIlha`; idem com `.troca` e `.github(id: "g")` (Enter → `.repassar`, Esc → `.fecharIlha`); e com `nil`: Enter → `.repassar`.
- [ ] **Passo 2: ver falhar** — `swift test --filter TecladoDaIlhaTests` → erro de compilação (`controleComFoco`/`.repassar` não existem).
- [ ] **Passo 3: implementar** — o parâmetro vem antes do `switch`: com foco, Enter → `.repassar`, Esc → `.fecharIlha`. Em `JanelaDaIlha`: `teclaDaIlha` mantém a guarda `!(firstResponder is NSText)` (campo de texto fica com as duas teclas); `sendEvent` passa `controleComFoco: !semFoco`, onde `semFoco = firstResponder == nil || firstResponder === self || firstResponder === contentView`; `.repassar` chama `super.sendEvent(evento)`. Comentário do bloco atualizado (cita o `KeyViewProxy` medido).
- [ ] **Passo 4: ver passar** — `swift test --filter TecladoDaIlhaTests` + `swift build` → PASS, 0 erros.
- [ ] **Passo 5: commit** — `fix: Enter e Esc não decidem o cartão do topo com outro controle em foco (INA-F89)`

### Tarefa 2: anúncio ao VoiceOver na chegada de pedido (A4-03)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/Interacao.swift` (junto de `ChegadaDeAvisos`)
- Mudar: `Sources/Inari/ModeloDoApp.swift` (`pendencias.didSet` e um método privado `anunciarChegada`)
- Teste: `Tests/InariNucleoTests/AnuncioDeChegadaTests.swift` (novo)

**Interfaces:**
- Produz: `public let intervaloEntreAnuncios: TimeInterval = 3`; `public func anuncioDeChegada(novos: [Pendencia.Tipo], esperando: Int, emReuniao: Bool, ultimoAnuncio: Date?, agora: Date) -> String?`.

- [ ] **Passo 1: testes que falham** — em português (ver como outros testes fixam `IdiomaDoApp`, se fixam):
  - `[.permissao]`, esperando 1 → `"Inari: pedido de permissão"`; `[.pergunta]`, esperando 1 → `"Inari: pergunta do Claude"`; `[.permissao]`, esperando 3 → `"Inari: 3 pedidos esperando"`.
  - `[.sessaoParada]` ou `[.turnoFalhou]` → `nil` (só permissão, pergunta e `pedidoNoApp` anunciam; `pedidoNoApp` usa o texto de permissão).
  - `emReuniao: true` → `nil`; `ultimoAnuncio` 2 s antes de `agora` → `nil`; 3 s antes → texto.
- [ ] **Passo 2: ver falhar** — `swift test --filter AnuncioDeChegadaTests` → símbolo não existe.
- [ ] **Passo 3: implementar** — textos por `tr` (en: "Inari: permission request", "Inari: question from Claude", "Inari: \(n) requests waiting"). `esperando` = quantas pendências de permissão/pergunta/pedidoNoApp estão abertas. No modelo: tipos novos = pendências cujo id não estava em `oldValue`; quando há texto, `NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [.announcement: texto, .priority: NSAccessibilityPriorityLevel.high.rawValue])` e guardar `ultimoAnuncio`.
- [ ] **Passo 4: ver passar** — `swift test --filter AnuncioDeChegadaTests` + `swift build`.
- [ ] **Passo 5: commit** — `feat: VoiceOver anuncia pedido de permissão ou pergunta que chega (INA-F89)`

### Tarefa 3: vistas — ações, seleção, movimento e rótulos (A4-02, A4-04, A4-05, menores)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/Inari/Ilha/IlhaView.swift`, `Sources/Inari/Ilha/MusicaNaPilula.swift`, `Sources/Inari/Raposinha/IconeDaRaposinha.swift`, `Sources/Inari/Raposinha/RaposinhaView.swift`, `Sources/Inari/Raposinha/JanelaDaRaposinha.swift`, `Sources/Inari/Telas/CartaoView.swift`, `Sources/Inari/Telas/AgendaView.swift`, `Sources/Inari/Telas/LojinhaView.swift`

- [ ] **A4-02:** em cada `onTapGesture` com `.isButton` da pílula (raposinha ~145; selos de alertas, perguntas, uso e cota ~584–620; `LetreiroDeMusica` e `BarrinhasDeMusica`; `IconeDaRaposinhaView`), acrescentar `.accessibilityAction { <mesma ação> }`.
- [ ] **A4-04:** `IdDoToque` ganha `reduzirMovimento: Bool` (passado no `.task(id:)`); em `tocar`, `withAnimation(reduzirMovimento ? nil : Self.molaDaVista)`.
- [ ] **A4-05:** no botão de cada opção em `CartaoView.perguntaView`: `.accessibilityAddTraits(marcada ? .isSelected : [])` e `.accessibilityHint(pergunta.multipla ? tr("Escolha uma ou mais", "Choose one or more") : tr("Escolha uma", "Choose one"))`.
- [ ] **A4-06:** rótulo do `AnelDeCota`: acrescenta `", no limite"` / `", at the limit"` quando `cota.noLimite && !cota.parada`.
- [ ] **A4-07:** botão "Tirar da lista" da Lojinha: o `Image` ganha `.frame(width: 24, height: 24).contentShape(Rectangle())`, mantendo o símbolo de 14 pt; `offset` passa a `x: 10, y: -10` para o símbolo ficar no mesmo lugar.
- [ ] **A4-09:** `RaposinhaSoltaView`: trocar `.accessibilityLabel("Raposinha")` por `.accessibilityHidden(true)`.
- [ ] **A4-10:** "Cancelar pedido" → `tr("Cancelar pedido para \(p.destino.nome): \(primeiraLinha)", "Cancel request to \(p.destino.nome): \(primeiraLinha)")` (a mesma primeira linha que a vista mostra); "Tirar da lista" (rótulo acessível) → `tr("Tirar da lista: \(nomes)", "Remove from list: \(nomes)")` com `nomes` = as peças juntadas por ", ".
- [ ] **Verificar** — `swift build` → 0 erros.
- [ ] **Commit** — `fix: ações, seleção e movimento reduzido para VoiceOver na ilha e na raposinha (INA-F89)`

## Ondas
Onda 1: Tarefas 1, 2, 3 (sem arquivo em comum).

## Fechamento
- Gate: `swift test` + `swift build` + `scripts/montar-app.sh`; prova no app montado (Enter/Esc sem foco ainda decidem; VoiceOver: anúncio, opções marcadas, ação dos selos); depois `scripts/voltar-para-develop.sh`.
- Próximo (fora): A4-08 escala de texto, A4-11 contraste dos contornos, A4-06 marcador visual sem cor, A4-07 demais alvos, suspeitas (foco em abas recolhidas, ordem de leitura).

## Andamento
- Tarefa 1: feita (onda 1, commit a2e7e99 junto com a Tarefa 2, `swift test --filter TecladoDaIlhaTests` → 9 passaram). Decisão: a linha `.repassar` do `switch` em `ModeloDoApp.executar` entrou no mesmo commit da Tarefa 2 — o arquivo é das duas.
- Tarefa 2: feita (onda 1, commit a2e7e99, `swift test --filter AnuncioDeChegadaTests` → 9 passaram).
- Tarefa 3: feita (onda 1, commit bd702c9, `swift build` → ok).
- Gate: `swift test` → 1163 passaram; `swift build` ok; `scripts/montar-app.sh` ok.
- Prova no app montado (árvore de acessibilidade lida pela API AX, a mesma que o VoiceOver usa; pedido falso pelo `inari-hook`):
  - Cartão de permissão chega e a ilha mostra Allow/Deny/Open session como botões com `AXPress`.
  - Atalho global abre a ilha com teclado; elemento focado = a janela; Return → hook recebeu `allow`. Enter sem foco segue decidindo.
  - Achado da prova: no selo do sino e na música, `.accessibilityAction` antes de `.accessibilityElement(children: .ignore)` se perdia (`AXPress` ausente). Corrigido em d6e4f97 (ação depois do elemento combinado).
  - Não reproduzível aqui: botão em foco pelo teclado exige "Navegação pelo teclado" ligada nos Ajustes do Sistema (`AppleKeyboardUIMode = 1` nesta máquina; o `AXFocused` não pega). Coberto pelo teste do núcleo e pela medição do `KeyViewProxy` num app de prova.
- Anúncio no app montado: observador AX no processo do Inari recebeu `AXAnnouncementRequested` com "Inari: permission request" (app em inglês) ao chegar um pedido.
- Decisão (rebase): a INA-F88 já trocou a chave do `IdDoToque` por `parado` (= Reduzir movimento ou encoberta), que cobre a parte principal do A4-04; fiquei com a dela e mantive só a mola do `passoDaVista` sem animação com Reduzir movimento. Depois do rebase: `swift test` → 1205 passaram; `swift build` ok.
- Não medido: a ação do sino e da música no app depois de 6667e35 (o app ficou disputado por provas de outras donas); botão em foco pelo teclado (ver acima); fala real do VoiceOver (só a notificação AX).
