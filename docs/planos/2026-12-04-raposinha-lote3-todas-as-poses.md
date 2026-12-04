# Raposinha: todas as poses do kit, cada uma na sua hora (INA-F24, lotes 3+4) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o operador aprovou os lotes 3 e 4 na INA-Q46 (04/12) e pediu "utilizar todas as animações, cada uma com a sua hora apropriada" (ouvindo música, dormir parada, falar quando chega aviso). A tabela com a hora de cada pose foi para ele na INA-Q50 (`side-session-notes/…/INA-F24-tabela-lote3.md`) e segue *assumida, a confirmar*. A INA-F28 (clique, birra `.brava`, lembretes, `.acenarOi`, `.comemorarComTrofeu`) mergeia antes; esta branch nasce depois dela.

**Objetivo:** as 18 poses do kit v1.4 que ainda não estão no app entram, cada uma ligada a um evento do Claude, a uma ação do operador ou ao sorteio do repouso; nenhuma pose fica sem hora.
**Arquitetura:** o `Coordenador` publica sinais do Claude (pedido enviado, respondeu, falhou, sessão começou/terminou) num `AsyncStream`; o `ModeloDoApp` repassa ao humor esses sinais, os avisos novos (diferença da lista de pendências, pelo tipo) e as ações do operador. O `HumorDaRaposinha` decide tudo (puro, testável): bases por prioridade, eventos de uma vez, sono por inatividade. Laço com duração-alvo permite gestos longos (música) e laços curtos de uma vez (impaciente).
**Branch:** `f24-lote3-todas-as-poses` a partir de `origin/develop` (depois do merge da F28)
**Verificação por tarefa:** `swift test --filter "ReacaoTests|TocadorDeReacaoTests|SequenciasDoKitTests|HumorTests|CoordenadorTests"` (os nomes reais das suítes que existirem) + `swift build`

## Restrições globais

- Não abrir o app; `scripts/montar-app.sh` só no worktree.
- Não mexer em `clique`, birra, lembretes, `.brava`, `.acenarOi`, `.comemorarComTrofeu` (F28); reaproveitar.
- Repouso, piscada e fala continuam nos ativos v1.3; a fala curta usa `v13-fala.webp` com `duracaoAlvo`.
- Reserva: pose nova sem ativo cai na imagem parada do repouso; nada pode ficar sem imagem.
- Reduzir Movimento: eventos viram a imagem parada (pose do meio) por 1,5 s, como hoje; o sorteio de gestos já é desligado.

## Foco de revisão

- API da F28 (PR #27): `lembretesMudaram(para:)` no lugar de `lembreteChegou`; a tela observa `humor.toque` (reação + repetição), não `humor.reacao`; `animacaoTerminou()` volta para brava → lembrete aberto → base. As bases desta branch entram dentro de "base".
- Prioridade das bases: brava > lembrete aberto (F28) > ampulheta > ouvindo > digitando > triste > dormindo > repouso. Teste: `HumorTests.prioridadeDasBases`.
- Evento de uma vez durante outra animação substitui e depois volta à base atual (que pode ter mudado). Teste: `eventoVoltaABaseAtual`.
- Sono: só a partir do repouso e após 10 min sem evento nem clique; qualquer sinal acorda tocando cochilando-e-acordando e depois o evento. Teste: `dormeEAcorda`.
- Sessões trabalhando: conjunto por id de sessão; Stop, StopFailure e SessionEnd tiram; SessionEnd de sessão desconhecida não quebra. Teste: `trabalhandoPorSessao`.
- Laço com `duracaoAlvo` termina (devolve true); laço sem alvo segue até cancelar. Teste: `lacoComAlvoTermina`.

## Decisões assumidas

- A tabela da INA-Q50, inteira. *assumida, a confirmar.*
- Cansada-suando toca quando o 3º Claude passa a trabalhar ao mesmo tempo (uma vez por subida). *assumida.*
- Música: gesto raro (peso 1) de ~20 s com a pose "ouvindo" (tem fones). *assumida.*
- Laços curtos de uma vez: impaciente ~3 s, fala de resposta ~3 s, fala de aviso ~2 s, música ~20 s.
- Sono: entrada pelo bocejo (uma vez) e depois dormindo em laço.

- INA-Q50 respondida (04/12): "ele pode digitar, ouvir música, fazer coisas assim do dia a dia enquanto tá standby, como se estivesse fazendo as coisas dele". Decisão: o sorteio do repouso ganha atividades do dia a dia — `.digitarSozinha` (sequência digitando, ~8 s) e `.lendoNotinha` como gesto, além da música (~20 s), pensar, coçar a orelha, farejar, espiar e bocejo.

## Tabela (o que o humor faz)

Bases: brava (F28) · `esperandoNoApp` → `.ampulheta` · pendência → `.ouvindo` · sessões trabalhando ≠ ∅ → `.digitando` · cota perto → `.triste` · 10 min parado → `.dormindo` · `.repouso`.
Uma vez: aviso permissão/pergunta → `.avisando` (fala 2 s) · sessaoParada → `.impaciente` · turnoFalhou → `.assustada` · sessaoSugerida → `.surpresa` · Stop → `.respondeu` (fala 3 s) · SessionStart → `.acenarOi` · SessionEnd → `.acenarTchau` · 3º trabalhando → `.cansada` · aprovar → `.comemoracao` · negar → `.resmungoFalando` · dispensar → `.escondendo` · conta trocou → `.trocarChapeu` · ilha abriu com avisos → `.lendoNotinha`.
Gestos (sorteio): + `.bocejo`, `.cocarOrelha`, `.farejar`, `.espiar`, `.pensar` (peso 1 cada), `.ouvirMusica` (peso 1).
Sono: `.bocejo` → `.dormindo` (base); acordar: `.acordar` (cochilando-e-acordando) → evento.

### Tarefa 1: ativos e casos novos da Reacao

**Risco:** não
**Arquivos:** Mudar `Sources/InariNucleo/Reacao.swift`, `Tests/InariNucleoTests/ReacaoTests.swift`; Gerar `Sources/Inari/Recursos/raposinha/kit/` (script)
- [ ] Rodar `scripts/importar-sequencias-do-kit.sh /private/tmp/claude-501/s/978212355390/scratchpad/kit-v14/inari resmungo-falando acenando-tchau surpresa pensando digitando impaciente-tamborilando cansada-suando assustada dormindo bocejo cochilando-e-acordando cocando-a-orelha farejando espiando escondendo trocando-de-chapeu lendo-a-notinha segurando-a-ampulheta` → 18 "ok"; as da F28 ficam no JSON.
- [ ] Casos novos (nomes da tabela) com `sequenciaDoKit`; `.avisando`/`.respondeu` = `v13-fala.webp` alvo 2/3 s (reserva `05-falando.webp`); `.ouvirMusica` = sequência `ouvindo` com alvo 20 s; `.impaciente` alvo 3 s; `paradas` = repouso v13 como reserva. `FonteDeReacao(sequencia:duracaoAlvo:)` se não existir.
- [ ] Teste: todo caso tem fonte que resolve no bundle real (`todaReacaoTemArte`); ver falhar, implementar, passar.

### Tarefa 2: laço com duração-alvo no tocador

**Risco:** não · **Depende de:** Tarefa 1
**Arquivos:** Mudar `Sources/InariNucleo/TocadorDeReacao.swift`, `Tests/InariNucleoTests/TocadorDeReacaoTests.swift`
- [ ] `lacoComAlvoTermina` (sequência de laço com alvo 1 s e ciclo de 0,64 s → toca ciclos inteiros até ≥ alvo — ou o arredondamento que `ciclos(duracaoDoCiclo:)` já usa —, devolve true); laço sem alvo segue até cancelar (teste existente).

### Tarefa 3: humor

**Risco:** não · **Depende de:** Tarefa 1
**Arquivos:** Mudar `Sources/InariNucleo/Reacao.swift` (HumorDaRaposinha, AgendaDoRepouso), testes do humor/agenda existentes
**Interfaces (produz):**
```swift
public enum SinalDoClaude: Sendable, Equatable {
    case pedidoEnviado(sessao: String), respondeu(sessao: String), falhou(sessao: String)
    case sessaoComecou(sessao: String), sessaoTerminou(sessao: String)
}
public enum AcaoDoOperador: Sendable { case aprovou, negou, dispensou }
extension HumorDaRaposinha {
    public mutating func sinal(_ s: SinalDoClaude, em instante: Date)
    public mutating func avisoChegou(_ tipo: Pendencia.Tipo, em instante: Date)   // tipo real do projeto
    public mutating func esperandoNoApp(_ sim: Bool)
    public mutating func operador(_ a: AcaoDoOperador, em instante: Date)
    public mutating func contaTrocou(em instante: Date)
    public mutating func ilhaAbriu(comAvisos: Bool, em instante: Date)
    // sono: dentro de tempoPassou(em:) (F28) ou, se não existir, num método igual
}
```
- [ ] Testes: os cinco do Foco de revisão + um por linha da tabela de eventos (pode ser parametrizado) + agenda sorteia os gestos novos e nunca a música duas vezes seguidas.

### Tarefa 4: sinais do Coordenador e fiação no app

**Risco:** não · **Depende de:** Tarefa 3
**Arquivos:** Mudar `Sources/InariNucleo/Coordenador.swift` (+ teste), `Sources/Inari/ModeloDoApp.swift`, `Sources/Inari/ModeloDeContas.swift` (aviso de troca), `Sources/Inari/Ilha/IlhaView.swift` ou onde a ilha abre, `Sources/Inari/Raposinha/RaposinhaView.swift` (relógio do sono se preciso)
- [ ] `Coordenador.sinais: AsyncStream<SinalDoClaude>` emitido em `aplicarSemEspera` para UserPromptSubmit, Stop, StopFailure, SessionStart, SessionEnd (teste: cada evento → um sinal com a sessão).
- [ ] `ModeloDoApp`: consome `sinais`; no `didSet` de `pendencias`, ids novos → `avisoChegou(tipo)`; `contains { $0.soltoNoApp }` → `esperandoNoApp`; `agir` aprovar/negar/dispensar → `operador(_:)`; troca de conta → `contaTrocou`; ilha abriu → `ilhaAbriu`.
- [ ] `swift build` + suíte inteira.
- [ ] Commit (1–4): `feat: raposinha usa todas as poses do kit, cada uma na sua hora (INA-F24)`

### Tarefa 5: README, prévia, bancada, gate (sessão dona)

## Ondas

Onda 1: Tarefa 1 · Onda 2: Tarefas 2 e 3 (arquivos disjuntos) · Onda 3: Tarefa 4 · Onda 4: Tarefa 5. Diff provável > 400 linhas → revisão final por `orquestracao:revisar`.

## Andamento

- [x] Tarefa 1
- [x] Tarefas 2–3
- [x] Tarefa 4
- [x] Tarefa 5 / gate
Tarefas 1–3: feitas (commit ebb770a, filtro → 84 ok, build ok)
Tarefa 4: feita (commit f9ea315, CoordenadorTests|ReacaoTests → 122 ok, build ok)
INA-Q50: atividades do dia a dia no standby (commit 63d1c3b, suíte → 574 ok)
Decisão: laço com alvo para no fim do 1º ciclo inteiro em que o total (com entrada) ≥ alvo — custo se errado: música dura 20,2 s em vez de 20.
Decisão: SessionEnd com motivo "other" não emite tchau (o app desktop encerra processos ociosos) — custo se errado: falta um tchau.
Decisão: aprovar comemora quando o botão é aceito, antes do aperto assíncrono no app do Claude — custo se errado: comemora um aperto que falhou.
Revisão (orquestracao:revisor): 0 críticos, 2 importantes corrigidos com teste (notinha não corta o aviso quando a ilha abre sozinha; idle_prompt tira a sessão do "trabalhando" — cobre o Esc sem Stop).
Menor (adiado): ordem entre o stream de sinais e a lista de pendências pode calar o `.respondeu` quando o Stop fecha a pendência da sessão.
Menor (adiado): música/digitar (20 s/8 s) não cedem à base nova até terminar.
Menor (adiado): SessionStart não olha `source` — compact automático acena oi; /clear acena tchau e oi.
Menor (adiado): troca de conta que termina em `.abriuNao` não troca o chapéu.
Menor (adiado): relógio do sono continua (sem efeito) se o modelo for liberado.
