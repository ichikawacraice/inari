# INA-F15 · Ilha recolhida mostra o pendente, e o pedido não some — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief da orquestradora (`briefs/inari/2026-12-04-INA-F15.md`) já decide o que construir; os desvios estão em "Decisões assumidas".

**Objetivo:** recolhida, a ilha diz o que está esperando (título do cartão mais importante + número); um pedido de permissão ou pergunta sem resposta não some depois de 115 s — fica como "esperando você no app" até ser decidido lá.
**Arquitetura:** o `Coordenador` deixa de tirar da lista o pedido cujo prazo venceu: solta o hook (`.semDecisao`, o aviso nativo do app assume) e marca a pendência `soltoNoApp`. Ela sai pelos sinais do INA-F11 (`PostToolBatch` do mesmo agente, `Stop`/`StopFailure` da sessão) e, só para as soltas, por `UserPromptSubmit` e `SessionEnd` da sessão, ou por Dispensar. A pílula ganha um título calculado no núcleo (`tituloDaPilula`) e uma largura que cresce com ele (`larguraFechada(…caracteresDoTitulo:notch:)`).
**Stack:** Swift 6, SwiftPM, SwiftUI, swift-testing.
**Branch:** `f15-pendencia-visivel` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Causa medida (orquestracao:depurar)

- Sintoma: o operador demorou a responder uma permissão e o cartão sumiu; recolhida, a pílula não mostrava nada.
- Causa: `Coordenador.receber` agenda `encerrar(id, com: .semDecisao)` para `esperaMaxima` (115 s); `encerrar` tira a pendência da lista (`Coordenador.swift`, tarefa de expiração). O pedido continua aberto no app do Claude (o hook devolveu "sem decisão", o aviso nativo assume), mas o Inari já não tem o cartão — e a pílula conta `avisosNaTela`, que caiu a 0.
- O teste `expiraSemDecisao` codificava o defeito (`#expect(pendencias.isEmpty)`). O teste que reproduz é o mesmo cenário com a expectativa certa: falha hoje.
- Conferido: pergunta da caixa por arquivo só some sozinha se quem grava pôs `expiraEm` (`CaixaDeCartoes.ler`); GitHub e troca sugerida não expiram (saem por Dispensar ou quando o motivo some). Fora do escopo.

## Restrições globais

- Textos da interface em PT-BR; identificadores em português sem acento.
- Nada exige Xcode: `swift build`, `swift test`, `scripts/montar-app.sh`.
- Área do INA-F6: `JanelaDaIlha.swift` — só uma linha nova (largura do notch), combinada com a dona do F6.
- Animação da raposinha é do INA-F12: aqui só o humor que já existe (`ouvindo` com pendência).

## Foco de revisão

- Pedido solto que nunca recebe sinal de fim (hook antigo sem `PostToolBatch`): o cartão tem Dispensar — teste em T1.
- Clique em Permitir num cartão que acabou de virar "no app": o cartão solto não oferece Permitir/Negar; `decidir(.permitir)` num solto só remove, não trava — teste em T1.
- `abandonar` (conexão caiu) num pedido já solto não deve apagá-lo — teste em T1.
- Título muito longo na pílula: a largura para em 640 e o texto corta com `…` — teste em T2.

## Decisões assumidas (*assumidas, a confirmar*)

- Ordem do título da pílula: pedido vivo (permissão/pergunta) → pedido solto no app → caixa por arquivo → troca sugerida → sessão parada / turno falhou → GitHub → lembrete. O que trava um agente vem primeiro. Custo se errado: trocar a ordem numa função.
- Formato `<o que> · <de onde>` ("Permitir start_session · Izanagi"), a ação primeiro porque é ela que se perde quando o texto corta. O brief sugeria o inverso.
- O número da pílula segue contando todo cartão na tela (inclusive lembrete e GitHub): todos esperam um clique para sair.
- Com notch, o título fica à direita do notch (alinhado à direita, antes do número); sem notch, logo depois da raposinha.
- "Abrir sessão" num pedido vivo solta o hook e o cartão fica (antes sumia).
- Pulso na chegada: o ponto laranja cresce e volta (0,35 s) a cada `pedidosDeAbrir`; sem pulso com "Reduzir movimento". Sem som novo.

### Tarefa 1: pedido solto no app (núcleo)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/Pendencia.swift`, `Sources/InariNucleo/Coordenador.swift`, `Sources/InariNucleo/ModeloDeCartao.swift`, `docs/contratos.md`
- Teste: `Tests/InariNucleoTests/CoordenadorTests.swift`, `Tests/InariNucleoTests/ModeloDeCartaoTests.swift`

**Interfaces:**
- Produz: `Pendencia.soltoNoApp: Bool` (padrão `false`, parâmetro no fim do `init` com padrão); `Coordenador.soltar(_ id: UUID)`; `ModeloDeCartao.nota: String?` (padrão `nil`).

- [x] **Passo 1: testes que falham** em `CoordenadorTests`:
  - trocar `expiraSemDecisao` por `pedidoVencidoFicaSoltoNoApp`: `Coordenador(esperaMaxima: .milliseconds(50))`; `receber(PermissionRequest)` devolve `.semDecisao`; `pendencias.count == 1`, `.first?.soltoNoApp == true`, `.first?.expiraEm == nil`. Comentário: reproduz o sumiço do INA-F15 (o pedido ficou 3 min sem resposta; aqui o prazo é encurtado).
  - `soltoSaiPeloPostToolBatchEStop`: dois soltos (s1 e s2); `PostToolBatch` de s1 tira o de s1; `Stop` de s2 tira o de s2.
  - `soltoSaiPorNovoPromptOuFimDaSessao`: solto em s1 sai com `UserPromptSubmit` de s1; outro solto sai com `SessionEnd` motivo `"other"`; solto de s2 não sai com eventos de s1.
  - `soltarLiberaOHookEMantemOCartao`: pedido vivo; `soltar(id)` → tarefa devolve `.semDecisao`; pendência fica com `soltoNoApp == true`; `soltar` de novo não muda nada.
  - `decidirSoltoRemove`: solto; `decidir(id, .permitir)` → lista vazia (Dispensar).
  - `abandonarSoltoNaoRemove`: solto; `abandonar(id)` → continua na lista.
  - `cliqueTardioNaoFazNada`: o pedido vencido fica, solto; depois do `decidir(.permitir)` nele (mesma regra de Dispensar), a lista é `[outra.id]`.
  - `ModeloDeCartaoTests` · `pedidoSoltoSoAbreOuDispensa`: permissão `soltoNoApp = true` → `acoes == [.abrirNoClaude, .dispensar]`, `nota == "Esperando você no app do Claude"`, `titulo` igual ao do pedido vivo; pergunta solta → mesmas ações, `perguntas` vazia; pedido vivo → `nota == nil`.
- [x] **Passo 2: ver falhar** — `swift test --filter "CoordenadorTests|ModeloDeCartaoTests"` → FAIL (não compila: `soltoNoApp`, `soltar`, `nota`).
- [x] **Passo 3: implementar**
  - `Coordenador`: um `private func soltarHook(_ id: UUID)` — cancela a expiração, retoma a continuação com `.semDecisao`, marca a pendência `soltoNoApp = true`, `expiraEm = nil`, notifica; sem continuação, nada. A tarefa de expiração chama `soltarHook`; `public func soltar(_:)` também. `abandonar` ignora id de pendência solta. Em `aplicarSemEspera`, `UserPromptSubmit` e `SessionEnd` (qualquer motivo) tiram os soltos da sessão. Atualizar o comentário de `esperaMaximaPadrao` (o cartão fica; só o hook é solto).
  - `cartao(de:)`: com `soltoNoApp`, `acoes = [.abrirNoClaude, .dispensar]`, `nota = "Esperando você no app do Claude"`, pergunta sem `perguntas`.
  - `docs/contratos.md:40,78`: dizer que o pedido vencido ou aberto no Claude fica como "esperando você no app" e sai pelos sinais acima ou por Dispensar.
- [x] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS, 0 erros.
- [x] **Passo 5: commit** — `fix: pedido sem resposta fica na ilha como "esperando você no app" (INA-F15)`

### Tarefa 2: título e largura da pílula (núcleo)

**Risco:** não
**Depende de:** Tarefa 1 (`soltoNoApp`)
**Arquivos:**
- Criar: `Sources/InariNucleo/TituloDaPilula.swift`, `Tests/InariNucleoTests/TituloDaPilulaTests.swift`
- Mudar: `Sources/InariNucleo/GeometriaDaIlha.swift`
- Teste: `Tests/InariNucleoTests/GeometriaDaIlhaTests.swift`

**Interfaces:**
- Produz:
  - `public func tituloDaPilula(pendencias: [Pendencia], tituloDaSessao: (Pendencia) -> String?, caixa: [CartaoDaCaixa], troca: Bool, github: [AvisoDoGitHub], lembretes: [TipoDeLembrete]) -> String?`
  - `public func larguraFechada(comAviso: Bool, comCota: Bool, caracteresDoTitulo: Int, notch: CGFloat) -> CGFloat`
  - `public func inicioDoTituloFechado(largura: CGFloat, notch: CGFloat) -> CGFloat`
  - `MedidasDaIlha.larguraFechadaMaxima: CGFloat = 640`

- [x] **Passo 1: testes que falham**
  - `TituloDaPilulaTests`:
    - nada → `nil`.
    - permissão viva `ferramenta: "mcp__ccd_session__start_session"`, título da sessão "Izanagi" → `"Permitir start_session · Izanagi"`; `ferramenta: "Bash"`, sem título da sessão, pasta `/x/inari` → `"Permitir Bash · inari"`.
    - permissão solta → `"Permitir Bash no app · inari"`; pergunta viva → `"Pergunta · inari"`; pergunta solta → `"Pergunta no app · inari"`; sessão parada → `"Esperando você · inari"`; turno falhou → `"O turno falhou · inari"`.
    - ordem: lembrete + GitHub + sessão parada + troca + caixa + solta + viva → o da viva; tirando um por vez, na ordem: solta, caixa (`"<titulo> · <projeto>"`, sem projeto só o título), troca (`"Trocar de conta"`), sessão parada, GitHub (`"<titulo> · <repositorio>"`), lembrete (`tipo.titulo`).
    - duas vivas → a mais antiga (primeira da lista).
  - `GeometriaDaIlhaTests` · `larguraFechadaComTitulo`:
    - `caracteresDoTitulo: 0` → igual a `larguraFechada(comAviso:comCota:)` (300 / 340), com ou sem notch.
    - sem notch, aviso, sem cota, 40 caracteres → 354; 10 caracteres → 300.
    - notch 200, aviso, sem cota, 20 caracteres → 572; 40 caracteres → 640.
    - `inicioDoTituloFechado(largura: 572, notch: 0) == 46`; `(largura: 572, notch: 200) == 394`.
- [x] **Passo 2: ver falhar** — `swift test --filter "TituloDaPilulaTests|GeometriaDaIlhaTests"` → FAIL (não compila).
- [x] **Passo 3: implementar**
  - Título: ordem e formatos das Decisões assumidas; nome curto da ferramenta = parte depois do último `__` (sem `__`, o nome inteiro; sem ferramenta, "ferramenta"); "de onde" = `tituloDaSessao(p) ?? p.projeto`.
  - Largura (constantes nomeadas): `por caractere 6,5`, `inicio sem notch 46`, `folga do notch 8`, `direita = 14 + (aviso ? 34 : 0) + (cota ? 66 : 0)`. Sem título: a função antiga. Sem notch: `46 + c·6,5 + direita`; com notch: `2·(notch/2 + 8 + c·6,5 + direita)`; resultado `min(max(base, ceil(bruta)), 640)`, `base` = a função antiga. Início: sem notch 46; com notch `largura/2 + notch/2 + 8`.
- [x] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS.
- [x] **Passo 5: commit** — `feat: título e largura da pílula recolhida (INA-F15)`

### Tarefa 3: a pílula e o cartão na tela (app)

**Risco:** não
**Depende de:** Tarefas 1 e 2
**Arquivos:**
- Mudar: `Sources/Inari/ModeloDoApp.swift`, `Sources/Inari/Ilha/IlhaView.swift`, `Sources/Inari/Telas/CartaoView.swift`, `Sources/Inari/Ilha/JanelaDaIlha.swift` (uma linha, área do INA-F6)

**Interfaces:**
- Consome: as da T1 e T2.

- [x] **Passo 1: `ModeloDoApp`** — `var larguraDoNotch: CGFloat = 0`; `var tituloDaPilula: String?` (chama a função do núcleo com `TitulosDeSessao.compartilhado.titulo(de:)`, `cartoesDaCaixa` sem resposta, `contas.sugestao != nil`, `github.avisos`, `lembretes`); `larguraDaPilula` usa a nova `larguraFechada` com `tituloDaPilula?.count ?? 0` e `larguraDoNotch`. Em `agir`, `.abrirNoClaude` num pedido vivo (`decisao(...) == .semDecisao` e `!p.soltoNoApp`) chama `coordenador.soltar(p.id)` em vez de `decidido` + `decidir`: o cartão fica.
- [x] **Passo 2: `JanelaDaIlha.atualizarTela`** — depois de `estado.alturaFechada = …`: `modelo.larguraDoNotch = larguraDoNotch(de: nova)`, com `auxiliaryTopLeftArea`/`auxiliaryTopRightArea` (`frame.width − esquerda − direita`; sem as duas, 0).
- [x] **Passo 3: `IlhaView.direitaDaPilula`** — com título: `HStack(spacing: 10)` com o título (`Text`, 12 pt semibold, `Paleta.texto`, `lineLimit(1)`, `truncationMode(.tail)`, `frame(maxWidth: .infinity, alignment: notch > 0 ? .trailing : .leading)`), o ponto + número e a cota; `padding(.leading, inicioDoTituloFechado(...))`. Sem título, como hoje. Acessibilidade: "\(avisos) esperando: \(titulo)". Pulso: `keyframeAnimator` na escala do ponto (1 → 1,6 → 1 em 0,35 s) com `trigger: modelo.pedidosDeAbrir`, desligado com `reduzirMovimento`.
- [x] **Passo 4: `CartaoView`** — com `m.nota`, uma linha 12 pt em `Paleta.laranja` acima das ações.
- [x] **Passo 5: ver compilar** — `swift build` + `swift test` → 0 erros, suíte verde; `scripts/montar-app.sh` → app montado.
- [x] **Passo 6: commit** — `feat: ilha recolhida mostra o cartão do topo e o pedido fica até ser decidido (INA-F15)`

## Ondas

- Onda 1: Tarefa 1
- Onda 2: Tarefa 2
- Onda 3: Tarefa 3

## Andamento

- Tarefa 1: feita (onda 1, commit 83403bb, `swift test --filter "CoordenadorTests|ModeloDeCartaoTests|InteracaoTests"` → 53/53, `swift build` ok)
- Decisão: o título da pílula descreve o mesmo cartão em que o Enter age (`cartaoDoTopo`, INA-F6, entrou na develop durante este item), em vez da ordem por prioridade das "Decisões assumidas" — pílula e teclado não podem apontar cartões diferentes — custo se errado: um lembrete pode aparecer na pílula antes de uma permissão; mudar a ordem vira mudar `cartaoDoTopo` e a ordem da tela juntos.
- Tarefa 2: feita (onda 2, `swift test --filter "TituloDaPilulaTests|GeometriaDaIlhaTests"` → 15/15, `swift build` ok; título via `cartaoDoTopo`)
- Tarefa 3: feita (onda 3, feita pela coordenadora; `swift test` → 448/448, `swift build` ok, `scripts/montar-app.sh` → app montado). Não conferida na tela: abrir o `build/Inari.app` do worktree repõe os hooks do `~/.claude/settings.json` nele (nota do INA-F6).
- Decisão: no modo compacto, o cartão solto mostra a nota ("Esperando você no app do Claude") no lugar do corpo, em laranja — a linha de 38 pt não cabe os dois — custo se errado: o comando some da linha compacta (segue no cartão normal e no "Abrir sessão").
- Autorrevisão: 1 ajuste (README e contrato do "Aberto no Claude" atualizados)
