# INA-F17 · Raposinha em repouso com variações — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

**Objetivo:** parada, a raposinha alterna gestos curtos e variados (piscadinha, inclinar a cabeça, olhar de lado, olhar para cima) em vez de piscar sem parar.
**Arquitetura:** a escolha do gesto e da espera mora no núcleo (`AgendaDoRepouso`, gerador aleatório injetado, testável sem relógio). A view só dorme a espera sorteada, pede o gesto ao `HumorDaRaposinha` e o toca: trecho de um WebP existente ou movimento por código sobre o PNG de repouso.
**Stack:** Swift 6, SwiftUI, Swift Testing.
**Branch:** `f17-repouso-variado` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter ReacaoTests` + `swift build`

## Causa medida

- `RaposinhaView` chamava `horaDePiscar()` a cada 6 s; `01-piscada.webp` dura 10 s e tem **3 piscadas** (quadros 1–14, 16–30, 32–46; esperas de 1,2 s, 2,45 s, 2,25 s e 0,95 s nos quadros 0, 15, 31, 47).
- Resultado: a piscada recomeça logo depois de acabar (6 s, 12 s ignorado, 18 s…) → ~3 piscadas a cada ~12 s, ~15 por minuto.

## Desenho

| Gesto (`Reacao`) | Como | Duração |
|---|---|---|
| `.piscada` | trecho do `01-piscada.webp`, quadros 1…14 (uma piscada) | ~1,05 s |
| `.inclinarCabeca` | trecho do `03-ouvindo.webp`, quadros 1…47 (inclina e volta) | ~2,4 s |
| `.olharDeLado` | código: PNG de repouso gira ±7° e anda ±4 pt, alternando o lado | 2,0 s |
| `.olharPraCima` | código: PNG de repouso sobe 4 pt e cresce 3 % | 2,0 s |

Agenda: espera sorteada entre **6 e 18 s** contada a partir do início do gesto anterior (maior que o gesto mais longo, então não se sobrepõem). Pesos: piscada 3, inclinar 2, lado 2, cima 2. Nunca repete o último gesto; também não repete o penúltimo, salvo se ele for a piscada. Consequências garantidas: piscadas nunca seguidas (≥ 12 s entre elas, ≤ 1 a cada 10 s), e quatro gestos seguidos têm ao menos três tipos; em 2 min cabem ≥ 6 gestos.

Gesto só toca com `atual == .repouso` (pendência e cota continuam mandando). Com "Reduzir movimento" a view não agenda gestos.

## Restrições globais
- Textos de interface em PT-BR, identificadores em português sem acento.
- Nada de arte ou código do coucou (MIT no código, mas o mascote e a mídia são reservados); só a ideia de sorteio + movimento por código.

## Foco de revisão
- Pendência chega no meio do gesto → a view troca de reação (task id muda) e o gesto some; ao terminar, a base manda. Coberto por `gestoSoEmRepouso`.
- Trecho com quadro inicial ≠ 0: os quadros anteriores precisam ser compostos (WebP com retalhos) sem aparecer. Conferido na prévia.
- Gesto não deve repetir em sequência nem piscar duas vezes seguidas. Coberto pelo teste de 2 min.

## Decisões assumidas
- *assumida, a confirmar:* usar o trecho do "ouvindo" como "inclinar a cabeça" no repouso. Custo se errado: o operador pode confundir com pendência; tirar é uma linha nos pesos.
- *assumida, a confirmar:* olhar de lado/para cima por código, até haver arte nova (pergunta ao operador com a lista de quadros).

### Tarefa 1: agenda e gestos no núcleo

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/Reacao.swift`
- Teste: `Tests/InariNucleoTests/ReacaoTests.swift`

**Interfaces — produz:**
- `Reacao` ganha `.inclinarCabeca`, `.olharDeLado`, `.olharPraCima`; `var trecho: ClosedRange<Int>?`; `var movimento: MovimentoDeRepouso?`; `static let gestosDeRepouso: [Reacao]`.
- `enum MovimentoDeRepouso { case lado, cima }`
- `struct AgendaDoRepouso { init(); mutating func proximo<G: RandomNumberGenerator>(usando: inout G) -> (espera: TimeInterval, gesto: Reacao) }`
- `HumorDaRaposinha.gesto(_ g: Reacao)` (substitui `horaDePiscar`): só troca se `atual == .repouso`.

- [ ] Testes: `doisMinutosTemTresGestosEPoucasPiscadas` (200 sementes de um gerador determinístico; soma esperas até 120 s; ≥ 3 tipos, piscadas ≤ 12 por sementes e média ≤ 1 a cada 10 s; nunca dois gestos iguais seguidos), `gestoSoEmRepouso`, `trechosDosGestos`.
- [ ] Ver falhar, implementar, ver passar: `swift test --filter ReacaoTests` + `swift build`.

### Tarefa 2: a view toca trecho e movimento

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:** Mudar: `Sources/Inari/Raposinha/RaposinhaView.swift`

- [ ] Laço de agenda no lugar do de 6 s (pula com Reduzir movimento).
- [ ] `tocar`: com `trecho`, compõe os quadros anteriores sem mostrar e para no fim do trecho; com `movimento`, mostra o PNG de repouso e anima `rotationEffect`/`offset`/`scaleEffect` (0,4 s ida, 1,2 s parado, 0,4 s volta).
- [ ] `swift build`; prévia (GIF) para o operador.

## Ondas
Onda 1: Tarefa 1 · Onda 2: Tarefa 2
