# Raposinha: carinho variado e birra de 2 min (INA-F28) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

## Desenho

**Pedido (operador, 04/12):** um clique deixa a raposinha feliz; quer outros gestos de carinho, alegria e agradecimento que já existam. Muitos cliques: ela resmunga e fica com a cara de brava ~2 min, sem aceitar clique. Se outra animação tocar por outro motivo nesse tempo, ela toca e depois volta à cara de brava até fechar os 2 min.

**O que já está pronto (conferido no app e no kit v1.4):**

| Gesto | Onde está | Entra no sorteio do clique |
|---|---|---|
| carinho (olhos de coração) | app | sim |
| comemoracao (olhos de estrela, mãos para cima) | app (já usada no "Bebi/Alonguei") | sim |
| acenando-oi | kit v1.4, fora do app | sim — importar |
| comemorando-com-trofeu | kit v1.4, fora do app | sim — importar |
| agradecer | não existe no kit | — |

Nenhuma pose estática de brava no kit; o último quadro do resmungo volta ao rosto neutro. A pose da ação do resmungo (quadro 07: olhos apertados, marca de irritação, vapor) serve de cara de brava, e o app já sabe achá-la (`TocadorDeReacao.parada`, mesma pose do "Reduzir movimento").

"Release concluído" não é evento do app; os eventos de uma vez que existem são os lembretes (água, alongar, comemoração). A F24 vai somar eventos do Claude depois; eles seguem a mesma regra sem mudança aqui.

**Abordagens para a birra:**
- A (escolhida): o `HumorDaRaposinha` guarda `fimDaBirra` e decide tudo; a view só agenda um despertar para o fim. Testável com tempo injetado.
- B: a view conta o tempo e bloqueia o toque. Espalha regra na tela e não se testa sem relógio.

**Decisões assumidas (a confirmar):**
- "Muitos cliques" segue o limiar de hoje: 3 cliques em 0,6 s. Custo se errado: trocar uma constante.
- Os 2 min contam do clique que dispara o resmungo.
- Durante a birra a `.brava` vence as bases (ouvindo, triste): o aviso pendente continua nos cartões da ilha. Custo se errado: uma linha em `animacaoTerminou`/`recalcularBase`.
- Gestos do repouso não acontecem na birra (já só acontecem em `.repouso`).
- Sorteio uniforme entre os 4, sem repetir o anterior.

**Objetivo:** clique sorteia 4 gestos felizes; cliques demais geram resmungo + 2 min de brava, com clique ignorado e eventos de uma vez tocando por cima.
**Arquitetura:** estado da birra no `HumorDaRaposinha` (`InariNucleo/Reacao.swift`); casos novos em `Reacao`; `RaposinhaView` mostra `.brava` parada e acorda o humor no fim da birra.
**Stack:** Swift 6, SwiftPM, Swift Testing.
**Branch:** `claude/ina-f28-carinho-e-birra-20d92e` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter ReacaoTests` + `swift build`

## Restrições globais
- Textos em PT-BR, identificadores sem acento.
- Não mexer no importador nem em `SequenciasDoKit.swift` (área da INA-F24); importar só pelo script como está.
- Tempo sempre injetado (`Date` por parâmetro); nenhum teste espera relógio.

## Foco de revisão
- Clique durante o resmungo (antes da cara de brava): ignorado — teste na Tarefa 2.
- Lembrete durante a birra depois dos 2 min: volta à base, não à brava — teste na Tarefa 2.
- `tempoPassou` antes do fim não tira a brava — teste na Tarefa 2.
- Fim da birra com reação de evento tocando: a reação termina e cai na base — teste na Tarefa 2.

### Tarefa 1: gestos novos no clique

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/Reacao.swift`
- Gerar: `Sources/Inari/Recursos/raposinha/kit/acenando-oi/`, `kit/comemorando-com-trofeu/`, `kit/sequencias.json` (pelo script)
- Teste: `Tests/InariNucleoTests/ReacaoTests.swift`

**Interfaces:**
- Produz: `Reacao.acenarOi`, `Reacao.comemorarComTrofeu`, `Reacao.gestosDeCarinho: [Reacao] = [.carinho, .comemoracao, .acenarOi, .comemorarComTrofeu]`, `HumorDaRaposinha.clique<G: RandomNumberGenerator>(em: Date, usando: inout G)` e `clique(em:)` com o gerador do sistema.

- [ ] Importar: `scripts/importar-sequencias-do-kit.sh <kit v1.4> acenando-oi comemorando-com-trofeu`
- [ ] Teste `cliqueSorteiaGestoDeCarinhoSemRepetir` (200 sementes, `GeradorFixo`): 40 cliques espaçados de 1 s; todo resultado em `gestosDeCarinho`, nunca igual ao anterior, os 4 aparecem.
- [ ] Ver falhar; implementar; `todoArquivoExiste` passa com as sequências novas.

### Tarefa 2: birra de 2 min

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:** os mesmos da Tarefa 1 (sem recursos).

**Interfaces:**
- Produz: `Reacao.brava` (fontes `[]`, paradas do resmungo: sequência `resmungo` para a pose), `HumorDaRaposinha.duracaoDaBirra: TimeInterval = 120`, `fimDaBirra: Date?`, `tempoPassou(em: Date)`.

- [ ] Testes: `cliquesDemaisResmungaEFicaBrava` (resmungo → `animacaoTerminou` → `.brava`, `fimDaBirra == clique + 120`); `birraIgnoraClique` (cliques durante resmungo e durante brava não mudam nada); `birraAcabaAosDoisMinutos` (`tempoPassou(+119)` segue brava, `+120` vai à base e `fimDaBirra == nil`); `eventoNaBirraTocaEVoltaABrava` (lembrete → beberAgua → terminou → brava); `eventoQueTerminaDepoisDaBirraVoltaABase`.
- [ ] Ver falhar; implementar; ver passar.

### Tarefa 3: a view mostra a brava e acorda no fim

**Risco:** não
**Depende de:** Tarefa 2
**Arquivos:** Mudar: `Sources/Inari/Raposinha/RaposinhaView.swift`

- [ ] `tocar(.brava)`: mostra `TocadorDeReacao.parada(reacao: .brava, …)` e não chama `animacaoTerminou`.
- [ ] `.task(id: humor.fimDaBirra)`: dorme até o fim e chama `humor.tempoPassou(em: Date())`.
- [ ] `swift build` + montar o app e provar: clique variado, 3 cliques → brava e toque ignorado, fim aos 2 min.

### Tarefa 4: lembretes em laço (escopo a mais, pedido do operador pela orquestradora)

**Risco:** não
**Arquivos:** `Sources/InariNucleo/Reacao.swift`, `Sources/Inari/ModeloDoApp.swift`, `Sources/Inari/Lembretes/RelogioDeLembretes.swift`, `Sources/Inari/Raposinha/RaposinhaView.swift`, `Tests/InariNucleoTests/ReacaoTests.swift`

Pedido: "quando aparece alerta de beber agua, ou de alongar, ela tem que aparecer bebendo agua ou alongando, se tiver os dois juntos ela intercala".

- `lembreteChegou(_:)` sai; entra `lembretesMudaram(para: [TipoDeLembrete])`, chamado pelo `didSet` de `ModeloDoApp.lembretes`.
- Lembrete aberto repete no lugar da base; dois abertos intercalam; o novo toca na hora; o que fechou (confirmado ou adiado) sai do laço.
- Na birra o lembrete toca uma vez e volta à brava; acabada a birra, o laço continua (*assumida, a confirmar*).
- A tela observa `toque` (reação + repetição) para tocar de novo o mesmo lembrete.

## Ondas
Onda 1: Tarefa 1 · Onda 2: Tarefa 2 · Onda 3: Tarefa 3 · Onda 4: Tarefa 4
