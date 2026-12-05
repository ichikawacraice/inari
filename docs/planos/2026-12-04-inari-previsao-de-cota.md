# Previsão de cota: aviso antes de acabar (INA-F55) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [x]`).

Desenho: dispensado — o brief do item (INA-F55, 04/12/2026) fixa o gatilho (~20 min antes), o texto, a regra de não repetir e a linha na aba Contas.

**Objetivo:** pelo ritmo das últimas leituras da janela de 5 h da conta em uso, prever a hora em que ela chega a 100%; se for antes da renovação, avisar ~20 min antes no cartão de troca sugerida (com o botão de troca, se houver conta com folga) e mostrar "acaba ~21:40 no ritmo atual" na linha da conta.
**Arquitetura:** a série de leituras, a reta e o gatilho moram no `InariNucleo` (`PrevisaoDeCota.swift`, funções puras + `HistoricoDeUso` + `VigiaDePrevisao`). O `ModeloDeContas` alimenta o histórico a cada montagem das linhas (a conta em uso é relida a cada 1 min), põe a linha discreta na `LinhaDeConta` e, quando o vigia dispara, troca a `sugestao` por uma `SugestaoDeTroca` com `previsao` — o mesmo cartão e o mesmo botão da INA-F7.
**Stack:** Swift 6.1, SwiftPM, SwiftUI, swift-testing.
**Branch:** `f55-previsao-de-cota` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter PrevisaoDeCotaTests` (Tarefa 1), `swift test --filter TrocaSugeridaTests` + `swift build`

## Restrições globais
- Textos da interface em PT-BR; identificadores em português sem acento.
- Nada de leitura de cota nova nem de chamada à API: só as leituras que já chegam.
- O histórico fica só em memória (não vai ao `cotas.json`).
- Horas no fuso da máquina (`TimeZone.current`, que é o de São Paulo no Mac do operador), formato `HH:MM`.

## Constantes (nomes e valores exatos)
- `janelaDoRitmo: TimeInterval = 30 * 60` — só leituras dos últimos 30 min entram na reta.
- `leiturasMinimas = 4`, `espacoMinimo: TimeInterval = 10 * 60` — menos que isso: não prevê.
- `ritmoMinimo = 0.05` (% por minuto) — abaixo disso: não prevê (parado ou caindo).
- `ajusteMinimo = 0.8` — R² da reta abaixo disso = ritmo instável: não prevê.
- `leituraVelha: TimeInterval = 10 * 60` — última leitura mais velha que isso em relação a `agora`: não prevê.
- `antecedenciaDoAviso: TimeInterval = 20 * 60`.
- `adiantamentoParaRepetir: TimeInterval = 15 * 60` — novo aviso na mesma janela só se a previsão adiantar ≥ 15 min em relação à do último aviso.
- `toleranciaDaJanela: TimeInterval = 10 * 60` — `renovaEm` que mudou menos que isso é a mesma janela (a API varia segundos).

## Foco de revisão
- Leituras repetidas (mesmo `lidaEm`, a montagem roda mais vezes que a leitura) não contam duas vezes.
- Janela que renovou (uso cai ou `renovaEm` muda) zera a série: nada de reta atravessando a renovação.
- Previsão que cai depois da renovação → sem aviso e sem linha.
- Aviso dispensado ("Agora não") não volta na leitura seguinte; volta só se a previsão adiantar 15 min ou numa janela nova.
- Conta em uso trocada → o histórico da outra não gera aviso (só a ativa é avaliada).

## Decisões assumidas
*Assumidas, a confirmar:*
- Reta por mínimos quadrados nos últimos 30 min; a hora prevista parte da **última leitura real** (`tUltima + (100 − usoUltimo) / ritmo`). Custo se errado: previsão alguns minutos fora.
- Só a janela de 5 h (o brief); a semana fica fora.
- Vale para Claude e Codex (a mesma `LinhaDeConta`); o cartão de previsão substitui o de limite se os dois chegarem juntos (é o mais informativo).
- Fuso da máquina em vez de fixar `America/Sao_Paulo` (o resto do app faz assim).
- Prova: variável `INARI_SERIE_DA_COTA` (`"50,53,56,59,62,65,68,71,74,77,80"`, um valor por minuto terminando agora, renovação em +90 min) substitui o histórico da conta Claude em uso.

### Tarefa 1: previsão no núcleo

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/PrevisaoDeCota.swift`
- Mudar: `Sources/InariNucleo/TrocaSugerida.swift` (campo `previsao`, `titulo`, texto), `Sources/InariNucleo/ApresentacaoDeContas.swift` (`LinhaDeConta.cincoHorasRenovaEm`, `LinhaDeConta.previsaoDeFim`)
- Teste: `Tests/InariNucleoTests/PrevisaoDeCotaTests.swift`

**Interfaces — produz:**
- `public struct LeituraDeUso: Sendable, Equatable { em: Date; uso: Double; renovaEm: Date? }`
- `public struct PrevisaoDeFim: Sendable, Equatable { acabaEm: Date; renovaEm: Date }`
- `public func preverFim(_ leituras: [LeituraDeUso], agora: Date) -> PrevisaoDeFim?` — filtra `em >= agora - janelaDoRitmo`; `nil` se: < `leiturasMinimas`, espaço < `espacoMinimo`, última mais velha que `leituraVelha`, última sem `renovaEm`, última com uso ≥ 100, ritmo < `ritmoMinimo`, R² < `ajusteMinimo`, ou `acabaEm >= renovaEm`. Ritmo e R² por mínimos quadrados em minutos.
- `public struct HistoricoDeUso: Sendable { init(); mutating func registrar(conta: String, _ l: LeituraDeUso); func leituras(conta: String) -> [LeituraDeUso]; mutating func substituir(conta: String, por: [LeituraDeUso]) }` — ignora leitura com `em` igual à última; zera a série da conta quando o uso cai > 1 ponto ou `renovaEm` difere da última em ≥ `toleranciaDaJanela`; descarta leituras mais velhas que `janelaDoRitmo` em relação à mais nova.
- `public struct VigiaDePrevisao: Sendable { init(); mutating func avaliar(conta: String, previsao: PrevisaoDeFim?, agora: Date) -> PrevisaoDeFim? }` — dispara quando `acabaEm - agora <= antecedenciaDoAviso`; um por janela (chave: conta + `renovaEm` com a tolerância); na mesma janela, de novo só se `acabaEm <= ultimoAviso.acabaEm - adiantamentoParaRepetir`.
- `public func textoDaPrevisaoNaLinha(_ p: PrevisaoDeFim, fuso: TimeZone = .current) -> String` → `"acaba ~21:40 no ritmo atual"`.
- `public func serieForcada(_ texto: String, agora: Date) -> [LeituraDeUso]?` — `"60,64,68"`: um valor por minuto terminando em `agora`, `renovaEm = agora + 90 min`; texto torto → `nil`.
- `SugestaoDeTroca`: `public var previsao: PrevisaoDeFim? = nil` (no `init`, parâmetro com padrão `nil`, último) e `public var titulo: String` (`"A cota vai acabar"` com previsão; `"Cota perto do limite"` sem). `texto` com previsão: `"No ritmo atual, a cota de <nomeEmUso> acaba às 21:40 (renova às 22:10)."` + o mesmo final de hoje (`" A conta Y tem N% (5 h)."` ou `" Nenhuma outra conta tem folga agora."`), com o prefixo `"Codex · "` do Codex. Formatação de hora com `TimeZone.current`; aceitar `fuso` num `func texto(fuso:)` interno usado pelos testes.
- `public func sugestaoPorPrevisao(_ linhas: [LinhaDeConta], previsao: PrevisaoDeFim, produto: Produto) -> SugestaoDeTroca?` — conta ativa do produto; destino = `contaComMaisFolga` das linhas do produto; `uso`/`janela` = 5 h da ativa.
- `LinhaDeConta.cincoHorasRenovaEm: Date? = nil` (preenchido em `linhasDeConta` a partir de `cinco?.renovaEm`) e `LinhaDeConta.previsaoDeFim: String? = nil` (o modelo preenche).

- [x] **Passo 1: testes que falham** (fuso fixo `America/Sao_Paulo` nos testes):
  - `rampaFirmePreve`: 11 leituras, 1 por min, 60→80 (2%/min), renova em +90 min → `acabaEm == última + 10 min`.
  - `poucasLeiturasNaoPreve` (3 leituras) e `espacoCurtoNaoPreve` (4 leituras em 6 min) → `nil`.
  - `ritmoInstavelNaoPreve`: 40, 70, 41, 72, 42, 75 → `nil` (R² baixo).
  - `paradoNaoPreve`: 50 em todas → `nil`.
  - `acabaDepoisDaRenovacaoNaoPreve`: rampa 1%/min de 20 com renovação em +30 min → `nil`.
  - `leituraVelhaNaoPreve`: `agora` = última + 11 min → `nil`.
  - `historicoIgnoraRepetidaEZeraNaRenovacao`: mesma `em` duas vezes → 1 leitura; uso 80 → 5 → série só com a nova; `renovaEm` +5 h → série zerada.
  - `historicoDescartaVelhas`: leitura de 40 min antes some.
  - `vigiaAvisaUmaVezPorJanela`: acaba em +30 min → nil; +19 min → dispara; +18 min → nil; +3 min (adiantou 16) → dispara; janela nova (+5 h) com +10 min → dispara.
  - `textoDoCartaoComPrevisao`: `"No ritmo atual, a cota de Casa acaba às 21:40 (renova às 22:10). A conta Outra tem 12% (5 h)."` e título `"A cota vai acabar"`; sem destino termina em `" Nenhuma outra conta tem folga agora."`.
  - `linhaDiscreta`: `"acaba ~21:40 no ritmo atual"`.
  - `serieForcadaLe`: `"60,64"` → 2 leituras em `agora-1min`, `agora`; `"x"` → `nil`.
- [x] **Passo 2: ver falhar** — `swift test --filter PrevisaoDeCotaTests` → erro de compilação (símbolos inexistentes).
- [x] **Passo 3: implementar** nos arquivos acima.
- [x] **Passo 4: ver passar** — `swift test --filter "PrevisaoDeCotaTests|TrocaSugeridaTests|ApresentacaoDeContasTests"` + `swift build` → PASS, 0 erros.
- [x] **Passo 5: commit** — `feat: previsão do fim da cota de 5 h no núcleo`.

### Tarefa 2: ligar no app, linha na aba Contas e contrato

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Mudar: `Sources/Inari/ModeloDeContas.swift`, `Sources/Inari/Telas/CartaoDeTrocaView.swift`, `Sources/Inari/Telas/ContasView.swift`, `docs/contratos.md`

- [x] `ModeloDeContas`: `@ObservationIgnored private var historico = HistoricoDeUso()`, `vigiaDePrevisao = VigiaDePrevisao()`; `serieForcada` lida uma vez de `INARI_SERIE_DA_COTA`. Em `montarLinhas`, depois de montar as linhas: para cada linha ativa com `usoCincoHoras`, `lidaEm`, registra `LeituraDeUso(em: lidaEm, uso:, renovaEm: cincoHorasRenovaEm)` (com a série forçada, `substituir` a da conta Claude ativa); `preverFim(historico.leituras(conta:), agora:)` → `linhas[i].previsaoDeFim = textoDaPrevisaoNaLinha(p)`. Com `avaliar && limiteDaSugestao != nil`, depois do vigia de troca: `vigiaDePrevisao.avaliar(conta:previsao:agora:)` (um vigia por produto) → `sugestao = sugestaoPorPrevisao(...)`.
- [x] `CartaoDeTrocaView`: título vem de `sugestao.titulo`.
- [x] `ContasView`: na linha com `previsaoDeFim`, um `Text` 11 pt `Paleta.secundario` abaixo da grade da linha ("acaba ~21:40 no ritmo atual"), sem mudar a altura das linhas sem previsão.
- [x] `docs/contratos.md`: subseção "Previsão do fim da cota (INA-F55)" sob Cotas, com as constantes, o texto e a variável da prova.
- [x] `swift build` + `swift test --filter "PrevisaoDeCotaTests|TrocaSugeridaTests"`; commit `feat: aviso de cota que vai acabar no ritmo atual`.

## Andamento
- Decisão: `espacoMinimo` fica 10 min; a rampa do teste e a série da prova ganham 11 leituras — com 1 leitura/min, 10 min de série é o mínimo para não avisar por um pico — custo se errado: o aviso sai ~5 min mais tarde numa janela que começa a correr.
- Tarefa 1: feita (onda 1, commit 58853e0, filtro Previsao|Troca|Apresentacao → 81 passando)
- Decisão: a série da prova fica no lugar das leituras reais enquanto o app roda (não só uma vez) — senão a primeira leitura real (uso menor) zera a série antes do aviso — custo se errado: nenhum fora da prova.
- Tarefa 2: feita (onda 2, feita pela coordenadora, swift build + filtro Previsao|Troca → 33 passando)
- Prova (05/12 00:05–00:13): `INARI_SERIE_DA_COTA` no build; linha "acaba ~00:07 no ritmo atual" e cartão "A cota vai acabar" com "Trocar para…". Achado: com a conta em uso sem a leitura de 5 h, `sugestaoPorPrevisao` devolvia nil depois de o vigia gastar o disparo — agora o uso vira 0 (o texto com previsão não o mostra) e o vigia só é consultado com o cartão montado.

## Ondas
Onda 1: Tarefa 1 · Onda 2: Tarefa 2
