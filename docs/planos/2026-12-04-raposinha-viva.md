# INA-F18 · Raposinha sempre viva — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

**Objetivo:** em repouso a raposinha nunca fica parada: respira, balança de leve e inclina para o lado do mouse com mola; os gestos do INA-F17 tocam por cima.
**Arquitetura:** os números do corpo (curva da respiração, balanços, atenção ao mouse, mola) moram no núcleo (`CorpoVivo`, funções puras). A `CorpoVivoView` (NSView que hospeda camadas) transforma isso em animações do Core Animation em laço — respiração e balanço rodam no servidor de janelas, sem CPU do app — e lê o mouse 10×/s, disparando uma `CASpringAnimation` quando o alvo muda. Os gestos do INA-F17 continuam como efeitos SwiftUI por fora.

> **Mudança medida no meio do caminho:** a primeira versão (pose calculada no app e `TimelineView` a 30 quadros/s) gastou ~5 % de CPU com a ilha recolhida; a meta é < 2 %. Trocada pelo Core Animation: 0,9 %.
**Stack:** Swift 6, SwiftUI, Swift Testing.
**Branch:** `f18-raposinha-viva` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter CorpoVivoTests` + `swift build`
**Medido:** CPU antes 0,6 % · depois 0,9 % (`top`, 12 amostras de 5 s, ilha recolhida)

## Desenho

Referência de comportamento: o mascote do coucou (sempre em movimento, cabeça segue o ponteiro, mudanças por mola). Nada de código ou arte dele.

| Camada | Como | Valores |
|---|---|---|
| Respiração | escala vertical (e metade na horizontal), âncora embaixo; perfil suavizado (inspira 40 % do ciclo, expira 60 %, `smoothstep`), não senoide pura | ciclo 3,6 s, amplitude 1,6 % |
| Balanço | rotação lenta, âncora embaixo, soma de duas senoides de períodos incomensuráveis (não repete visivelmente) | ±1,2°, períodos 5,3 s e 8,9 s |
| Atenção ao mouse | alvo = `clamp(dx / alcance, -1, 1)`, com `dx` = mouse − centro da raposinha na tela, `alcance` 600 pt; atenua para metade quando o mouse está a mais de 900 pt; mola subamortecida (passa um pouco e volta) | inclinação máx 5°, passo máx 3 pt; mola rigidez 60, amortecimento 9 |

- Gestos (INA-F17: piscada, inclinar, olhar de lado/para cima) continuam como estão e somam por cima; a respiração não para.
- Roda nos dois estados da ilha (pílula de 28 pt e aberta): a pílula é onde ela fica quase sempre, e a inclinação para o mouse se vê mesmo pequena.
- "Reduzir movimento": `TimelineView` pausado e pose neutra.
- Janela fora da tela (oclusão: outra app em tela cheia, tela dormindo, Space sem a ilha): pausado, pela `NSWindow.occlusionState`.
- Quadro: 30 por segundo no máximo.

## Restrições globais
- Textos de interface em PT-BR, identificadores em português sem acento.
- Nada de arte ou código do coucou.
- CPU em repouso < 2 % (antes: 0,6 % médio, 12 amostras de 5 s pelo `top`, ilha recolhida).

## Foco de revisão
- Mouse parado longe: a mola assenta e a raposinha não treme (passo grande do relógio depois de pausa não explode a mola). Teste `passoGrandeNaoExplode`.
- Mouse cruzando de um lado para outro: inclina para o lado certo. Teste `inclinaParaOMouse`.
- Pose sempre limitada (nunca passa de ~1,3 × o limite com o sobressinal). Teste `poseLimitada`.
- Reduzir movimento: pose neutra. Teste `reduzirMovimentoFicaNeutra`.

## Decisões assumidas
- *assumida, a confirmar:* movimento também na pílula recolhida (28 pt). Custo se errado: uma condição no `paused`.
- *assumida, a confirmar:* só eixo horizontal do mouse (a ilha mora no topo; o mouse está quase sempre abaixo dela).

### Tarefa 1: pose viva no núcleo

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/CorpoVivo.swift`
- Teste: `Tests/InariNucleoTests/CorpoVivoTests.swift`

**Interfaces — produz:**
- `public struct PoseDoCorpo: Equatable, Sendable { escalaX, escalaY: Double; inclinacao: Double /* graus */; deslocamentoX: Double; static let neutra }`
- `public struct Mola: Sendable { posicao, velocidade: Double; mutating func avancar(para alvo: Double, dt: Double) }` — passos internos de no máx 1/120 s; `dt` limitado a 0,25 s.
- `public struct CorpoVivo: Sendable { mutating func pose(em t: TimeInterval, mouseDX: Double?, reduzirMovimento: Bool) -> PoseDoCorpo }` — `mouseDX` nil = sem mouse (alvo 0).

- [ ] Testes: `respiraNoCiclo` (escalaY em t=0 é 1; máximo ≈ 1,016 dentro do ciclo; t=3,6 volta a ≈1), `inclinaParaOMouse` (dx=+400 por 2 s → inclinação > 2; dx=−400 → < −2), `passoGrandeNaoExplode` (dt de 10 s → posição finita e ≤ limite), `poseLimitada` (1000 quadros com mouse alternando → |inclinação| ≤ 5×1,3+1,2+... ≤ 8), `reduzirMovimentoFicaNeutra`.
- [ ] Ver falhar, implementar, ver passar: `swift test --filter CorpoVivoTests` + `swift build`.

### Tarefa 2: view com TimelineView, mouse e oclusão

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Mudar: `Sources/Inari/Raposinha/RaposinhaView.swift`

- [ ] `TimelineView(.animation(minimumInterval: 1/30, paused: reduzirMovimento || !visivel))` em volta da imagem; pose viva aplicada antes dos efeitos dos gestos.
- [ ] Centro da raposinha na tela por um `NSViewRepresentable` mínimo (guarda o `NSView`, converte `bounds` para a tela); observa `NSWindow.didChangeOcclusionStateNotification` para `visivel`.
- [ ] `swift build`; ver na prévia e no app.

## Ondas
Onda 1: Tarefa 1 · Onda 2: Tarefa 2
