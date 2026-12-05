# Sessão travada ou em loop (INA-F51) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief decide o quê (cartão "Sessão travada?", Abrir sessão e Ignorar, sem progresso e laço, Claude e Codex) e manda medir os limites; a medição abaixo fecha os números.

**Objetivo:** avisar na ilha ("Sessão travada?") quando uma sessão do Claude ou do Codex está em turno sem progresso há muito tempo, ou repete a mesma ação ou o mesmo erro.
**Arquitetura:** uma vigia pura (`VigiaDeTravamento`, struct sem relógio próprio) recebe cada evento de hook com o instante e responde, por sessão, se há alarme. O `Coordenador` alimenta a vigia em todo `receber`, reconcilia o cartão `.sessaoTravada` da sessão e roda um tique de 15 s no relógio que para quando o Mac dorme (`SuspendingClock`). Para ter os eventos, o Claude passa a mandar `PreToolUse`, `PostToolUse` e `PostToolUseFailure` de toda ferramenta; o Codex ganha `PreToolUse`.
**Stack:** Swift 6, SwiftPM, Swift Testing.
**Branch:** `f51-sessao-travada` a partir de `origin/develop`.
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`.

## Medição (04/12/2026, 30 dias, 1.864 sessões do Claude, 439 mil ferramentas; 11 sessões do Codex)

Detalhe e scripts: `docs/medicoes/2026-12-04-sessao-travada.md`.

- Silêncio do modelo (entre eventos, sem ferramenta rodando): p50 2,1 s · p99 21 s · p99,99 134 s. Simulando a regra com 10 min, os disparos que sobram são: Mac dormindo (várias sessões no mesmo minuto), turno interrompido sem `Stop`, comando que passou muito do próprio timeout (ex.: `until … sleep` sem prazo, 11 min) — os dois últimos são travas reais.
- Ferramentas longas: Bash até o timeout pedido (máx. 600 s); Agent fica calado mas o subagente manda os próprios eventos; `wait`/`wait_agent`/`sleep` do Codex chegam a 49 min de espera legítima.
- Repetição por rodada (lote de ferramentas): mesma ação 5 vezes seguidas dentro de 5 min = 4 casos em 30 dias, todos a mesma sessão repetindo chamada a um servidor MCP que falhava. Sem a janela de 5 min, 37 casos, quase todos esperas por fundo (`until grep … sleep`), legítimas. Mesmo erro 5 vezes seguidas = 3 casos (todos "Error POSTing to endpoint"); 4 vezes = 75 rajadas curtas que se resolvem sozinhas.
- Custo do hook a mais: `inari-hook` com evento que não espera leva 4,7 ms (p50) e 6,5 ms (p90) por chamada; Pre + Post ≈ 10 ms por ferramenta.

## Restrições globais
- Textos da interface em PT-BR; identificadores em português sem acento.
- Nada de Xcode: `swift build`, `swift test`.
- Teste sem relógio real: instantes injetados na vigia e no coordenador.
- Não mexer em `Decisao.swift`, `RegraDeSempre.swift` (INA-F48) nem `EnvioDeMensagem.swift`, `AjustesDoInari.swift`, `Caminhos.swift` (INA-F47). `EventoDeHook.swift` é comum: só acrescentar campos no fim.

## Regras (valores fixos)
- `LimitesDeTravamento()` padrão: `silencio = 600` s, `folgaDeComando = 60` s, `repeticoes = 5`, `janelaDeRepeticao = 300` s.
- **Turno começa:** `UserPromptSubmit` (zera tudo da sessão, inclusive "ignorada"). Qualquer evento de ferramenta (`PreToolUse`, `PostToolUse`, `PostToolUseFailure`, `PostToolBatch`, `PermissionRequest`) também marca "em turno" (Inari aberto no meio do turno).
- **Turno acaba:** `Stop`, `StopFailure`, `Notification` `idle_prompt`, `SessionEnd` (qualquer motivo), `Interrupt` (Codex), `PostToolUseFailure` com `is_interrupt = true`. Limpa ferramentas abertas, rodadas e alarmes; "ignorada" continua até o próximo `UserPromptSubmit`.
- **Ferramenta aberta:** `PreToolUse` abre (chave `tool_use_id`; sem ele, `ferramenta#n`); `PostToolUse`/`PostToolUseFailure` fecha pela chave ou, sem id, a mais antiga com o mesmo nome. Folga da ferramenta:
  - sem prazo (`nil`) para espera declarada ou humana: `AskUserQuestion`, `ExitPlanMode`, `EnterPlanMode`, `mcp__ccd_session__start_session`, `mcp__computer-use__request_access`, `mcp__computer-use__request_full_control`, e nomes que começam com `request_user_input`; no Codex também `wait`, `wait_agent`, `sleep`.
  - `Bash` com `run_in_background = true`: 0.
  - campo numérico em ms na entrada, o primeiro achado entre `timeout`, `timeout_ms`, `wait_for_output_ms`: `ms / 1000 + folgaDeComando`, com `timeout` do Bash limitado a 600 000.
  - `Bash` sem `timeout`: `120 + folgaDeComando`.
  - qualquer outra: 0.
- **Sem progresso:** em turno, nenhuma ferramenta aberta com folga `nil`, e `t > max(ultimoEvento + silencio, inicio + folga de cada aberta)`. `ultimoEvento` = instante do último evento da sessão (qualquer agente).
- **Rodada:** por sessão e agente (`agent_id`, ausente = principal). Claude: `PreToolUse` junta a ação (`ferramenta` + entrada em JSON de chaves ordenadas), `PostToolUseFailure` junta o erro (`error`), `PostToolUse` marca sucesso; fecha no `PostToolBatch` do mesmo agente. Codex: `PreToolUse` junta a ação e o `PostToolUse` fecha a rodada (Codex não tem `PostToolBatch` nem `PostToolUseFailure`).
- **Mesma ação:** rodada fechada com o mesmo conjunto de ações da anterior soma 1; diferente recomeça em 1 com o início dela. Alarma quando a contagem chega a 5 e `inicio da 5ª − inicio da 1ª ≤ 300`; depois de ligado, fica até uma rodada diferente ou o fim do turno.
- **Mesmo erro:** rodada só com erros (nenhum sucesso) e o mesmo conjunto de erros da anterior soma 1; rodada com sucesso zera. Alarma com 5. Fica até uma rodada diferente ou o fim do turno.
- **Prioridade do motivo:** mesmo erro > mesma ação > sem progresso.
- **Cartão:** tipo `.sessaoTravada`, título "Sessão travada?", cabeçalho = título da sessão (já vem do `cartao(de:tituloDaSessao:)`), corpo = a frase do motivo, ações `[.abrirNoClaude, .dispensar]` (a tela mostra "Abrir sessão" cheio e "Ignorar"). Ignorar = `decidir(id, .semDecisao)`: some e a vigia ignora a sessão até o próximo `UserPromptSubmit`.
- **Frases:**
  - `semProgresso(minutos:)`: `"Nenhum passo novo há \(m) min."`
  - `mesmaAcao(ferramenta:vezes:)`: `"Repetiu \(ferramenta) com a mesma entrada \(n) vezes seguidas."`
  - `mesmoErro(erro:vezes:)`: `"O mesmo erro \(n) vezes seguidas: \(erro)"`, com `erro` na primeira linha e cortado em 80 caracteres (`…`).
- O cartão não aparece enquanto a sessão tem pedido aberto na ilha (permissão ou pergunta, vivo ou solto no app, ou pergunta do Codex): ela espera o operador.

## Foco de revisão
- Pedido de permissão parado 20 min no app → nenhum "Sessão travada?" (teste na Tarefa 3).
- `Bash` com `timeout: 600000` rodando 9 min → nenhum alarme; 11 min → alarme (Tarefa 1).
- Cinco chamadas iguais em paralelo num só lote → não é laço (Tarefa 1).
- Ignorar → nada mais da sessão até o próximo prompt, mesmo com novo silêncio (Tarefa 3).
- `AskUserQuestion` agora passa pelo `PreToolUse` sem matcher: continua um só cartão de pergunta (Tarefa 2 garante uma entrada só por evento; Tarefa 3, um cartão).

## Decisões assumidas
- Limites 10 min / 5 rodadas / 5 min da medição acima, *assumida, a confirmar*. Custo se errado: alarme falso raro ou trava percebida tarde; muda num número.
- Hooks de toda ferramenta no Claude (Pre, Post, PostToolUseFailure) em vez de ler o transcript, *assumida, a confirmar*: +~10 ms por ferramenta; o operador precisa clicar Instalar hooks de novo (a tela mostra "não instalado" até lá). ADR registra.
- Codex: só laço de mesma ação e silêncio; laço de erro fica de fora (sem evento de falha), *assumida, a confirmar*.
- "Ignorar" reaproveita `.dispensar`, com rótulo "Ignorar" só neste cartão; o desfecho mostra "Dispensado". *assumida, a confirmar*.
- Relógio que para no sono (`SuspendingClock`): Mac dormindo não conta como silêncio.

### Tarefa 1: eventos novos e a vigia

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/EventoDeHook.swift` (só acrescentar)
- Criar: `Sources/InariNucleo/VigiaDeTravamento.swift`
- Teste: `Tests/InariNucleoTests/VigiaDeTravamentoTests.swift`, `Tests/InariNucleoTests/EventoDeHookTests.swift`

**Interfaces:**
- Produz em `EventoDeHook`: `idDaFerramenta: String?` (`tool_use_id`), `erro: String?` (`error`), `interrompido: Bool?` (`is_interrupt`); parâmetros novos no fim do `init`, com padrão `nil`.
- Produz:
  ```swift
  public struct LimitesDeTravamento: Sendable, Equatable {
      public var silencio: TimeInterval        // 600
      public var folgaDeComando: TimeInterval  // 60
      public var repeticoes: Int               // 5
      public var janelaDeRepeticao: TimeInterval // 300
      public init(silencio: TimeInterval = 600, folgaDeComando: TimeInterval = 60, repeticoes: Int = 5, janelaDeRepeticao: TimeInterval = 300)
  }
  public enum MotivoDeTravamento: Sendable, Equatable {
      case semProgresso(minutos: Int)
      case mesmaAcao(ferramenta: String, vezes: Int)
      case mesmoErro(erro: String, vezes: Int)
      public var frase: String
  }
  public struct VigiaDeTravamento: Sendable {
      public init(limites: LimitesDeTravamento = .init())
      public mutating func registrar(_ evento: EventoDeHook, produto: Produto, em t: TimeInterval)
      public mutating func ignorar(_ sessao: String)
      public func alarme(de sessao: String, em t: TimeInterval) -> MotivoDeTravamento?
      public var sessoesEmTurno: [String] { get }
  }
  ```
  `minutos` = `Int((t - ultimoEvento) / 60)`.

- [ ] **Passo 1: testes que falham** (`VigiaDeTravamentoTests`, instantes em segundos, eventos montados à mão):
  - `eventoDecodificaCamposDeFalha` (em `EventoDeHookTests`): JSON com `tool_use_id`, `error`, `is_interrupt: true` → os três campos.
  - `silencioDeDezMinutosAlarma`: prompt em 0, `PostToolUse` em 10 → `alarme(em: 609)` nil, `alarme(em: 611)` = `.semProgresso(minutos: 10)`.
  - `bashComTimeoutLongoNaoAlarmaAntesDoPrazo`: prompt 0, `PreToolUse` Bash `{"command":"x","timeout":600000}` em 10 → nil em 669, alarme em 671.
  - `bashSemTimeoutUsaDezMinutos`: Pre Bash sem timeout em 10 → nil em 609, alarme em 611 (folga 180 < silêncio 600).
  - `esperaHumanaNaoAlarma`: Pre `AskUserQuestion` em 10 → nil em 5000; Codex Pre `wait` → nil em 5000.
  - `subagenteContaComoProgresso`: Pre `Agent` em 10; eventos com `agente: "a1"` a cada 300 s até 1500 → nil em 1500; alarme em 2101 se nada mais chegar.
  - `fimDeTurnoApagaAlarme`: alarme ativo; `Stop` → nil. Idem `Notification idle_prompt`, `StopFailure`, `PostToolUseFailure` com `interrompido: true`.
  - `cincoRodadasIguaisAlarmam`: 5× (Pre Bash `ls` + Post + PostToolBatch) a cada 10 s → após a 4ª nil; após a 5ª `.mesmaAcao(ferramenta: "Bash", vezes: 5)`; uma 6ª rodada com `pwd` → nil.
  - `rodadasIguaisLentasNaoAlarmam`: as mesmas 5 rodadas a cada 100 s (span 400) → nil.
  - `chamadasIguaisNoMesmoLoteNaoSaoLaco`: 5 Pre Bash `ls` antes de um só PostToolBatch → nil.
  - `mesmoErroCincoVezesAlarma`: 5 rodadas (Pre `mcp__x__y` + PostToolUseFailure `error: "Error POSTing to endpoint:"` + PostToolBatch) → `.mesmoErro(erro: "Error POSTing to endpoint:", vezes: 5)`; rodada com PostToolUse de sucesso zera.
  - `codexFechaRodadaNoPostToolUse`: produto `.codex`, 5× (Pre Bash `ls` + Post) a cada 10 s → `.mesmaAcao`.
  - `ignorarValeAteOProximoPrompt`: alarme; `ignorar("s1")` → nil mesmo em t muito maior; `UserPromptSubmit` e novo silêncio → alarma.
  - `frases`: as três frases exatas da seção Regras; erro com 2 linhas e 120 caracteres vira a primeira linha cortada em 80 com `…`.
- [ ] **Passo 2: ver falhar** — `swift test --filter VigiaDeTravamentoTests` → falha de compilação: `VigiaDeTravamento` não existe.
- [ ] **Passo 3: implementar** `EventoDeHook` (campos) e `VigiaDeTravamento.swift` pelas Regras. Estado por sessão num `private struct`; rodada por agente; JSON canônico pela codificação de `ValorJSON` com `.sortedKeys`.
- [ ] **Passo 4: ver passar** — `swift test --filter "VigiaDeTravamentoTests|EventoDeHookTests"` + `swift build` → PASS, 0 erros.
- [ ] **Passo 5: commit** — `feat: vigia de sessão travada ou em loop (INA-F51)`

### Tarefa 2: hooks de toda ferramenta

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/InstaladorDeHooks.swift:36-60`
- Teste: `Tests/InariNucleoTests/InstaladorDeHooksTests.swift`

**Interfaces:**
- Produz: `eventosDoClaude` = `PermissionRequest` (nil, 130), `PreToolUse` (nil, 130), `Notification`, `Stop`, `StopFailure`, `SessionStart`, `SessionEnd`, `UserPromptSubmit`, `PostToolBatch` (nil, 5), `PostToolUse` (nil, 5), `PostToolUseFailure` (nil, 5). Saem as duas entradas de `PreToolUse` com matcher e o `PostToolUse` com matcher. `eventosDoCodex` ganha `PreToolUse` (nil, 5) logo depois de `PermissionRequest`.

- [ ] **Passo 1: testes que falham** — ajustar os testes que listam os eventos para a lista nova; novo `cadaEventoDoClaudeTemUmaEntradaSo`: depois de `comHooks`, `PreToolUse` e `PostToolUse` têm exatamente 1 bloco do Inari, sem `matcher`; `PostToolUseFailure` existe. `codexGanhaPreToolUse`.
- [ ] **Passo 2: ver falhar** — `swift test --filter InstaladorDeHooksTests` → FAIL nos novos.
- [ ] **Passo 3: implementar** a lista nova, com comentário de uma linha: "Toda ferramenta: a vigia de sessão travada (INA-F51) precisa do começo, do fim e da falha".
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS.
- [ ] **Passo 5: commit** — `feat: hooks de toda ferramenta para a vigia (INA-F51)`

### Tarefa 3: cartão "Sessão travada?" no coordenador e na tela

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Mudar: `Sources/InariNucleo/Pendencia.swift` (tipo `.sessaoTravada`; campo `motivoDoTravamento: MotivoDeTravamento? = nil`)
- Mudar: `Sources/InariNucleo/Coordenador.swift`
- Mudar: `Sources/InariNucleo/ModeloDeCartao.swift` (caso `.sessaoTravada`)
- Mudar: `Sources/InariNucleo/TituloDaPilula.swift` (`"Sessão travada?"`)
- Mudar: `Sources/InariNucleo/Reacao.swift` (`.sessaoTravada: tocar(.assustada)`)
- Mudar: `Sources/Inari/Telas/CartaoView.swift` (`rotulo(.dispensar)` = "Ignorar" quando `pendencia.tipo == .sessaoTravada`)
- Teste: `Tests/InariNucleoTests/CoordenadorTests.swift`, `Tests/InariNucleoTests/ModeloDeCartaoTests.swift`

**Interfaces:**
- Consome: `VigiaDeTravamento`, `MotivoDeTravamento`, `LimitesDeTravamento` (Tarefa 1).
- Produz no `Coordenador`:
  - `init(…, limitesDeTravamento: LimitesDeTravamento = .init(), relogio: @Sendable @escaping () -> TimeInterval = Coordenador.relogioQueDorme)` — novos parâmetros no fim.
  - `public static let relogioQueDorme: @Sendable () -> TimeInterval` — segundos de um `SuspendingClock` desde uma referência fixa.
  - `public func verificarTravamentos()` — reconcilia o cartão de todas as sessões em turno.
  - Em `receber` (todo envelope, antes do resto): `vigia.registrar(evento, produto: envelope.produtoEfetivo, em: relogio())`, guarda o último envelope da sessão (pasta, `sessaoDoApp`, produto do cartão) e, depois de tratar o evento, reconcilia a sessão. Liga um tique (`Task` que dorme 15 s em `.suspending` e chama `verificarTravamentos()`) quando há sessão em turno e não há tique; o tique termina quando `sessoesEmTurno` fica vazio.
  - Reconciliar a sessão: motivo = `vigia.alarme`, ou `nil` se a sessão tem pendência de permissão/pergunta (viva, solta ou pergunta do Codex). Sem motivo e com cartão → remove. Com motivo e sem cartão → cria (id novo). Com os dois → atualiza o `motivoDoTravamento` no lugar. `notificar()` só se a lista mudou.
  - `decidir`/`encerrar` de um `.sessaoTravada` → `vigia.ignorar(sessao)` antes de remover.

- [ ] **Passo 1: testes que falham** (relógio injetado numa caixa mutável; `verificarTravamentos()` chamado à mão; limites padrão):
  - `silencioViraCartaoTravada`: prompt em 0, Post em 10, relógio 611, `verificarTravamentos()` → 1 pendência `.sessaoTravada`, `motivoDoTravamento == .semProgresso(minutos: 10)`.
  - `eventoNovoTiraOCartaoDeSilencio`: depois do anterior, `PostToolUse` → sem `.sessaoTravada`.
  - `lacoViraCartaoNaHora`: 5 rodadas iguais (sem chamar `verificarTravamentos`) → cartão `.mesmaAcao`.
  - `pedidoAbertoSeguraOCartao`: `PermissionRequest` (em `Task`, fica esperando), relógio 1200, `verificarTravamentos()` → só a permissão.
  - `ignorarSilenciaAteOProximoPrompt`: cartão; `decidir(id, .semDecisao)`; relógio +2000; `verificarTravamentos()` → nada; `UserPromptSubmit` + relógio +611 + verificar → cartão de novo.
  - `perguntaPeloPreToolUseSemMatcherNaoDuplica`: um `PreToolUse` `AskUserQuestion` → 1 pendência `.pergunta`.
  - `ModeloDeCartaoTests.cartaoDeSessaoTravada`: título "Sessão travada?", corpo = frase, ações `[.abrirNoClaude, .dispensar]`.
- [ ] **Passo 2: ver falhar** — `swift test --filter "CoordenadorTests|ModeloDeCartaoTests"` → falha de compilação (`.sessaoTravada`).
- [ ] **Passo 3: implementar** pelas Interfaces; os `switch` exaustivos que o compilador apontar ganham o caso novo (`TituloDaPilula`, `Reacao`, `ModeloDeCartao`).
- [ ] **Passo 4: ver passar** — `swift test` (suíte inteira, < 1 min) + `swift build` → PASS.
- [ ] **Passo 5: commit** — `feat: cartão Sessão travada? na ilha (INA-F51)`

### Tarefa 4: documentação

**Risco:** não
**Depende de:** Tarefas 1–3
**Arquivos:**
- Mudar: `docs/contratos.md` (campos lidos; tabela de eventos com `PreToolUse`/`PostToolUse`/`PostToolUseFailure` de toda ferramenta; hooks gravados; seção "Sessão travada" com as Regras)
- Criar: `docs/adr/2026-12-04-hooks-de-toda-ferramenta-para-sessao-travada.md`
- Criar: `docs/medicoes/2026-12-04-sessao-travada.md` e os scripts `docs/medicoes/2026-12-04-sessao-travada/{medir,simular,repeticoes,codex}.py`

- [ ] **Passo 1:** escrever; `swift build` → 0 erros.
- [ ] **Passo 2: commit** — `docs: contrato, ADR e medição da sessão travada (INA-F51)`

## Ondas
- Onda 1: Tarefas 1, 2
- Onda 2: Tarefa 3
- Onda 3: Tarefa 4 (a sessão que coordena)

## Andamento
- Decisão: ondas em série (Tarefa 2 antes da 1) — as duas compilam no módulo InariNucleo e uma pela metade quebra o build da outra — custo: alguns minutos a mais.
- Decisão: sem teste novo `codexGanhaPreToolUse`/`cadaEventoDoClaudeTemUmaEntradaSo` — `codexInstalaOitoEventosComArgumento` e `instalaEmArquivoAusente` (PreToolUse == [uma entrada sem matcher]) já provam — custo: nenhum.
- Tarefa 2: feita (onda 1, commit 0d71100, `swift test --filter InstaladorDeHooksTests` → 26 passaram, `swift build` → ok)
- Decisão: a janela da mesma ação desliza com as últimas 5 rodadas iguais (a executora fixara no início da 1ª) — um laço que começa devagar e acelera tem de alarmar — custo: nenhum; teste `lacoQueAceleraAlarma`.
- Decisão (executora): com vários erros/ações no conjunto, a frase mostra o menor em ordem alfabética; alarme da sessão vem do primeiro agente em ordem alfabética — custo: frase menos exata em lote misto.
- Tarefa 1: feita (onda 1, commit da3aac5, `swift test --filter "VigiaDeTravamentoTests|EventoDeHookTests"` → 31 passaram, `swift build` → ok)
- Decisão (executora): `intervaloDoTique` injetável no init (padrão 15 s); "pedido aberto" = pendência `.permissao`/`.pergunta` da sessão; vigia só registra depois dos guards de id repetido — custo: cartão volta até 15 s depois de a permissão sair.
- Tarefa 3: feita (onda 2, commit 4b2eb80, `swift test` → 899 passaram, `swift build` → ok)
- Tarefa 4: feita (onda 3, commits 74834b6 e 9de410a: ADR, medição com scripts, contratos.md)
- Decisão (autorrevisão): silêncio só alarma em sessão de que já chegou um `PreToolUse` — com hooks antigos ainda instalados, um build de 10 min pareceria trava — custo: sessão sem nenhuma ferramenta não ganha alarme de silêncio; teste `semPreToolUseOSilencioNaoAlarma`.
