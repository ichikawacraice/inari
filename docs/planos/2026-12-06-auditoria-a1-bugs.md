# Auditoria A1 · bugs de lógica (INA-F86) — plano

Desenho: dispensado — conserto de bugs apontados pela auditoria, cada um com causa lida no código e conserto sugerido no relatório; as escolhas novas estão em "Decisões assumidas".

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

**Objetivo:** corrigir os achados importantes A1-01 a A1-06 do relatório `docs/auditorias/2026-12-06-bugs.md` (A1-07 é da INA-F87) e os menores baratos A1-10 e A1-11, cada um com um teste que reproduz.
**Arquitetura:** cada conserto fica na camada onde o valor ruim nasce (núcleo `InariNucleo` sempre que dá; o app só quando a falha é dele). Nenhuma abstração nova: segue os padrões que o código já tem (`.bak` do arquivo torto, como `agenda.json` e `lojinha.json`; sinais do `Coordenador` para o humor).
**Stack:** Swift 6, SwiftPM, swift-testing (`@Test`, `#expect`).
**Branch:** `f86-auditoria-bugs` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` das suítes da tarefa + `swift build`

## Restrições globais
- Textos da interface em PT-BR com a versão inglesa pelo `tr("pt", "en")`, como o resto do código.
- Identificadores em português sem acento.
- Não tocar `Sources/InariNucleo/GuardaRoupa.swift`, `Sources/InariNucleo/Roteiro.swift` nem os testes deles (área da INA-F85).
- Não tocar `docs/contratos.md` nas tarefas: a sessão que coordena atualiza o contrato no fim (Tarefa 8).
- Teste espera por evento, nunca por relógio; relógio injetado onde já existe.

## Foco de revisão
- Agenda com disco cheio: o pedido vencido não sai e continua na lista (não some); o que passou de 12 h continua virando aviso "não foi enviado" mesmo sem disco → teste na Tarefa 5.
- Sessão com `AskUserQuestion` aberta (espera sem prazo) e silêncio longo não pode ser dada como sumida → teste na Tarefa 3.
- `Stop` atrasado não pode fechar permissão nova, mas o `Stop` em ordem continua fechando a do próprio turno → teste na Tarefa 4.
- Conta com 429 em espera não deve impedir o descarte da chave para sempre: a rodada que de fato tentou todas descarta → teste na Tarefa 2.
- Uso de cota 100,4 vindo do serviço não vira erro de formato → teste na Tarefa 1.

## Decisões assumidas
- *A1-02, assumida, a confirmar:* uso fora de 0…100 é **limitado** a 0…100 (não recusado). Motivo: um 100,4 legítimo do serviço viraria "erro de formato" e esconderia a cota; o lixo extremo (1e300) vira 100% em vez de derrubar o app. Custo se errado: um valor absurdo aparece como 100% em vez de "?".
- *A1-04, assumida, a confirmar:* turno sem nenhum evento por 60 min (além do prazo das ferramentas abertas) é dado como sumido: a raposinha para de "trabalhar" por ele e o cartão "Sessão travada?" dele sai. Ferramenta de espera sem prazo aberta (pergunta ao operador) nunca expira. Custo se errado: sessão viva e travada há mais de 1 h perde o cartão (o primeiro evento novo dela volta a ligar tudo).
- *A1-05, assumida, a confirmar:* a ordem de chegada no socket vale como ordem dos eventos; `Stop`/`StopFailure`/`Interrupt` só fecham pedidos que chegaram antes deles.
- *A1-06:* fila de retomada ilegível vai para `paradas-por-cota.json.bak` (substitui um antigo), como a Agenda; sem cartão novo de aviso (fica como próximo).
- *A1-01:* falha de gravação ao agendar devolve a recusa nova `.semDisco` ("Não consegui gravar o pedido"); ao cancelar, desfaz o cancelamento (o pedido continua na lista, como está no disco).

---

### Tarefa 1: cota fora de 0…100 não derruba o app (A1-02)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/Cotas.swift` (struct `Janela`)
- Criar: `Tests/InariNucleoTests/CotasTests.swift`

**Interfaces:**
- Produz: `Janela.init(uso:renovaEm:)` e `Janela.init(from:)` guardam `uso` sempre em 0…100 (não finito vira 0). O resto do código não muda.

- [x] **Passo 1: testes que falham** (suite `CotasTests`):
  - `usoForaDoIntervaloFicaEntreZeroECem`: `Janela(uso: 1e300).uso == 100`, `Janela(uso: -5).uso == 0`, `Janela(uso: 100.4).uso == 100`, `Janela(uso: 0).uso == 0`, `Janela(uso: 100).uso == 100`, `Janela(uso: 42.5).uso == 42.5`.
  - `corpoComUsoEnormeNaoPassaDeCem`: `cotaDoCorpo` de `{"seven_day":{"utilization":1e300},"five_hour":{"utilization":-3}}` → `semana.uso == 100`, `cincoHoras?.uso == 0`.
  - `cacheComUsoEnormeNaoPassaDeCem`: `JSONDecoder` (datas iso8601) decodifica `{"x":{"semana":{"uso":1e300}}}` como `[String: Cota]` → `semana?.uso == 100`.
- [x] **Passo 2: ver falhar** — `swift test --filter CotasTests` → FAIL nos três.
- [x] **Passo 3: implementar** — `init(uso:)` limita; `init(from:)` próprio decodifica `uso` (Double) e `renovaEm` (opcional) e chama o `init(uso:renovaEm:)`. Mantém `Codable`/`Equatable`.
- [x] **Passo 4: ver passar** — `swift test --filter "CotasTests|LeitorDeCotasTests|ApresentacaoDeContasTests|AutenticacaoDoCodexTests"` + `swift build` → PASS.

### Tarefa 2: espera por 429 não conta como rodada completa (A1-03)

**Risco:** não (a chave só deixa de ser apagada num caso a mais; nada novo é guardado)
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/LeitorDeCotas.swift:199-204` (ramo `tentarDepois` de `relerTodas`)
- Teste: `Tests/InariNucleoTests/LeitorDeCotasTests.swift`

- [x] **Passo 1: teste que falha** `ativaComChaveRuimPreservaChaveQuandoOutroPerfilAguarda`, com os dublês que o arquivo já usa: perfil salvo que decifra e recebe 429 (`retryAfter: "120"`) numa primeira leitura; depois a config da conta ativa passa a ter texto que não decifra; `reler()` com o relógio 30 s adiante (o perfil ainda em espera) → `!= .chaveNaoServe` e o cofre dublê não recebeu `apagar`. Na mesma prova, relógio 200 s adiante (espera vencida) com o perfil também ilegível → `.chaveNaoServe` (a rodada que tentou todas ainda descarta).
- [x] **Passo 2: ver falhar** — `swift test --filter LeitorDeCotasTests` → FAIL no primeiro `#expect`.
- [x] **Passo 3: implementar** — no ramo `tentarDepois`, somar `puladas += 1` (a conta não foi verificada). Atualizar o comentário da linha 216.
- [x] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS.

### Tarefa 3: turno de sessão que sumiu expira (A1-04)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/VigiaDeTravamento.swift` (`LimitesDeTravamento`, novo método)
- Mudar: `Sources/InariNucleo/Coordenador.swift` (`verificarTravamentos`)
- Mudar: `Sources/InariNucleo/Reacao.swift` (`SinalDoClaude`, `HumorDaRaposinha.sinal`)
- Teste: `Tests/InariNucleoTests/VigiaDeTravamentoTests.swift`, `Tests/InariNucleoTests/CoordenadorTests.swift`, `Tests/InariNucleoTests/ReacaoTests.swift`

**Interfaces:**
- Produz: `LimitesDeTravamento.abandono: TimeInterval` (padrão `3600`, novo parâmetro do `init` com valor padrão, último da lista).
- Produz: `VigiaDeTravamento.expirarAbandonadas(em t: TimeInterval) -> [String]` — encerra o turno (como `encerrarTurno`) e devolve, em ordem alfabética, as sessões em turno com `t > max(ultimoEvento + abandono, maior inicio + folga das abertas)`; sessão com aberta de folga `nil` nunca expira.
- Produz: `SinalDoClaude.turnoSumiu(sessao: String)`; o humor trata como `.falhou` (tira de `sessoesTrabalhando`, `recalcularBase()`, sem tocar reação).
- `Coordenador.verificarTravamentos()` chama `vigia.expirarAbandonadas(em: relogio())` antes de reconciliar; para cada uma emite `.turnoSumiu`, reconcilia o cartão dela (sai o "Sessão travada?") e notifica se a lista mudou.

- [x] **Passo 1: testes que falham**
  - Vigia `turnoSemEventoPorUmaHoraExpira`: limites `abandono: 100`; `UserPromptSubmit` + `PreToolUse` (Bash sem timeout, folga 180) em t=0 → `expirarAbandonadas(em: 150) == []`, `expirarAbandonadas(em: 181) == ["s1"]`, depois `sessoesEmTurno == []` e `alarme(de:"s1", em: 200) == nil`.
  - Vigia `esperaSemPrazoNuncaExpira`: `PreToolUse` de `AskUserQuestion` aberto → `expirarAbandonadas(em: 10_000) == []`.
  - Coordenador `turnoDeSessaoQueSumiuSaiDoHumorEDaVigia`: relógio manual (o dublê `ir(para:)` do arquivo), limites `silencio: 10, abandono: 100`; `UserPromptSubmit` e `PreToolUse` (Bash `timeout: 1000` ms) em t=0; relógio 80 → `verificarTravamentos()` cria o cartão `.sessaoTravada`; relógio 200 → `verificarTravamentos()` → o cartão some e o próximo sinal depois dos dois do turno é `.turnoSumiu(sessao: "s1")`.
  - Humor `turnoSumiuTiraASessaoDoTrabalho`: `pedidoEnviado("s1")` → `.digitando`; `turnoSumiu("s1")` → volta a `.repouso`.
- [x] **Passo 2: ver falhar** — `swift test --filter "VigiaDeTravamentoTests|CoordenadorTests|ReacaoTests"` → erro de compilação (`abandono`/`turnoSumiu` não existem).
- [x] **Passo 3: implementar** conforme Interfaces; nenhum `switch` sobre `SinalDoClaude` fica sem o caso novo (`swift build` aponta).
- [x] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS.

### Tarefa 4: `Stop` atrasado não fecha pedido mais novo (A1-05)

**Risco:** não
**Depende de:** Tarefa 3 (mesmo `Coordenador.swift`)
**Arquivos:**
- Mudar: `Sources/InariNucleo/EventoDeHook.swift` (`Envelope`)
- Mudar: `Sources/InariNucleo/Socket.swift` (`ServidorDeSocket.receber`)
- Mudar: `Sources/InariNucleo/Coordenador.swift` (`receber`, `aplicarSemEspera`, `removerOfertas`, `encerrar`)
- Teste: `Tests/InariNucleoTests/CoordenadorTests.swift`, `Tests/InariNucleoTests/SocketTests.swift`

**Interfaces:**
- Produz: `Envelope.ordem: UInt64` (padrão `0`, fora das `CodingKeys`: não viaja no JSON do hook; o `init` ganha `ordem: UInt64 = 0` por último). `0` = sem ordem (testes antigos e chamadas diretas) e é tratado como "sempre fecha", o comportamento de hoje.
- `ServidorDeSocket` numera cada envelope decodificado com um contador que só sobe (começa em 1), na fila serial onde `receber(_:_:)` já roda, antes de criar a `Task`.
- `Coordenador` guarda a ordem de cada pedido que espera resposta (`[UUID: UInt64]`, limpo em `encerrar`). No `Stop`, `StopFailure` e `Interrupt` (Codex), só entram em `resolvidos` os pedidos com ordem `0`, ou quando o evento tem ordem `0`, ou ordem do pedido `<` ordem do evento. As ofertas e encomendas de `removerOfertas` seguem a mesma regra.

- [x] **Passo 1: testes que falham**
  - Coordenador `stopDeTurnoAnteriorNaoFechaPermissaoNova`: entrega `UserPromptSubmit` (ordem 2) e `PermissionRequest` (ordem 3) da sessão s1 e espera a pendência; depois `Stop` de s1 com ordem 1 → a pendência continua na lista e `decidir` com a decisão de permitir que o arquivo já usa chega ao hook.
  - Coordenador `stopEmOrdemFechaPermissaoDoTurno`: `PermissionRequest` ordem 1, `Stop` ordem 2 → pendência some e o hook recebe `.semDecisao` (o comportamento de hoje continua).
  - Socket `servidorNumeraEnvelopesEmOrdemDeChegada`: dois clientes enviados em sequência (o segundo só depois da resposta do primeiro) → `aoReceber` vê ordens 1 e 2.
- [x] **Passo 2: ver falhar** — `swift test --filter "CoordenadorTests|SocketTests"` → erro de compilação (`ordem` não existe).
- [x] **Passo 3: implementar** conforme Interfaces.
- [x] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS.

### Tarefa 5: Agenda só envia o que gravou como "em envio" (A1-01)

**Risco:** não (o dado no disco fica mais seguro, não menos)
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/Agenda.swift` (`RecusaDoAgendamento`, novo `desfazerVencimento`)
- Mudar: `Sources/Inari/ModeloDaAgenda.swift`
- Mudar: `Sources/Inari/Telas/AgendaView.swift:252-257` (frase da recusa nova)
- Teste: `Tests/InariNucleoTests/AgendaTests.swift`, criar `Tests/InariTests/ModeloDaAgendaTests.swift`

**Interfaces:**
- Produz: `RecusaDoAgendamento.semDisco`; frase `tr("Não consegui gravar o pedido", "Could not save the request")`.
- Produz: `Agenda.desfazerVencimento(_ pedidos: [PedidoAgendado])` — tira de `emEnvio` e devolve à lista (ordenada) os pedidos dados, sem mexer em `tentativas`.
- `ModeloDaAgenda.init(enviador:criador:arquivo:gravador:)` com `gravador: @escaping @Sendable (Data, URL) throws -> Void = ModeloDaAgenda.gravarComRename` (o corpo de hoje: temporário 0600 + `rename`, lançando erro quando falha). `gravar()` passa a devolver `Bool`; `mudou()` devolve `@discardableResult Bool`.
- `passo(agora:)` deixa de ser `private` (interno, para o teste). Depois de `vencidos`, se a gravação falhar: `desfazerVencimento` dos não perdidos, republica `pedidos`, e segue só com os perdidos (que só viram aviso). Nada vai ao enviador sem gravação boa.
- `agendar`: gravação falhou → desfaz (`agenda.cancelar(pedido.id)`) e devolve `.semDisco`. `cancelar`: gravação falhou → reinsere o pedido (desfaz).

- [x] **Passo 1: testes que falham**
  - `AgendaTests.desfazerVencimentoDevolveOPedido`: agenda com um pedido vencido → `vencidos` tira e põe em `emEnvio`; `desfazerVencimento` → `pedidos` volta a ter ele, `emEnvio` vazio, `tentativas` igual.
  - `ModeloDaAgendaTests.agendaNaoEnviaQuandoFalhaGravarEmEnvio` (`@MainActor`): arquivo temporário com um pedido para `agora - 10 s` (gravado com `Agenda.codificar()`; o pedido construído direto, sem `agendar`, que recusa hora passada); gravador dublê que lança; enviador e criador dublês que contam chamadas; `passo(agora: Date())`, depois alguns `await Task.yield()` → enviador com 0 chamadas, `modelo.pedidos.count == 1`, e o arquivo no disco ainda decodifica com o pedido em `pedidos`.
  - `ModeloDaAgendaTests.agendarSemDiscoRecusa`: gravador que lança → `agendar(...) == .semDisco` e `pedidos` vazio.
- [x] **Passo 2: ver falhar** — `swift test --filter "AgendaTests|ModeloDaAgendaTests"` → erro de compilação.
- [x] **Passo 3: implementar** conforme Interfaces. Os dublês de `EnviaMensagem`/`CriaSessao`: ver os protocolos no núcleo.
- [x] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS.

### Tarefa 6: fila de retomada ilegível é guardada; data de renovação inexistente é recusada (A1-06, A1-10)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/RetomadaPorCota.swift` (`EstadoDaRetomada`, `horaDaRenovacao`)
- Mudar: `Sources/Inari/ModeloDeRetomada.swift:164-167` (`ler()` usa a função nova)
- Teste: `Tests/InariNucleoTests/RetomadaPorCotaTests.swift`

**Interfaces:**
- Produz: `EstadoDaRetomada.carregar(_ arquivo: URL) -> EstadoDaRetomada` — ausente = vazio; não decodifica = move para `<arquivo>.bak` (apaga um `.bak` antigo antes) e devolve vazio; lido = o estado (formato antigo continua aceito).
- `horaDaRenovacao` com mês e dia: aceita a data só se o calendário devolve o mesmo mês e dia pedidos (sem normalizar 29/02 para 01/03).

- [x] **Passo 1: testes que falham**
  - `filaIlegivelDeRetomadaVaiParaOBak`: pasta temporária, `paradas-por-cota.json` com `{"paradas": 3}` → `carregar` devolve `paradas == []`, o arquivo não existe mais e o `.bak` tem os bytes originais.
  - `filaAusenteEhVazia` e `filaLidaVolta` (um estado codificado ida e volta).
  - `horaDaRenovacaoNaoNormalizaDiaQueNaoExiste`: `resets Feb 29 at 9am (America/Sao_Paulo)` com `depoisDe` = 15/01/2027 → devolve 29/02/2028 09:00 em São Paulo (o primeiro dos dois anos testados que tem o dia), e `resets Feb 30 at 9am (America/Sao_Paulo)` → `nil`.
- [x] **Passo 2: ver falhar** — `swift test --filter RetomadaPorCotaTests` → FAIL/erro de compilação.
- [x] **Passo 3: implementar** conforme Interfaces.
- [x] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS.

### Tarefa 7: datas da Lojinha sempre no calendário gregoriano (A1-11)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/CalendarioDeDatas.swift` (`contem` e quem lê ano/mês/dia do calendário recebido)
- Teste: `Tests/InariNucleoTests/CalendarioDeDatasTests.swift`

**Interfaces:**
- Por dentro, o calendário recebido vira `Calendar(identifier: .gregorian)` com o `timeZone` dele antes de ler ano, mês e dia. Assinaturas públicas iguais.

- [x] **Passo 1: teste que falha** `datasDaLojinhaMantemNatalComCalendarioHebraico`: calendário `.hebrew` com fuso `America/Sao_Paulo`; 25/12/2026 12:00 em São Paulo → `CalendarioDeDatas.ativa(em:calendario:disponiveis:)` devolve `id == "natal"` (com `disponiveis` contendo as peças do Natal, como os testes do arquivo já fazem).
- [x] **Passo 2: ver falhar** — `swift test --filter CalendarioDeDatasTests` → FAIL.
- [x] **Passo 3: implementar.**
- [x] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS.

### Tarefa 8 (sessão que coordena): contrato e relatórios

- [x] `docs/contratos.md`: Agenda (gravação falhou → não envia; recusa "Não consegui gravar o pedido"), retomada (`paradas-por-cota.json` torto vai para `.bak`), cotas (uso limitado a 0–100), sessão sem evento por 60 min sai do trabalho e do cartão de travada.
- [x] `docs/auditorias/`: os cinco relatórios de 06/12/2026, e no de bugs o desfecho de cada achado.

## Ondas
- Onda 1: Tarefas 1, 3, 5, 6
- Onda 2: Tarefas 2, 4, 7
- Depois: Tarefa 8 (sessão que coordena)

## Fora deste plano (próximo)
- A1-07: INA-F87.
- A1-08 (lembrete vencido no sono entregue fora da janela) e A1-09 (início do dia no horário de verão histórico de 2018): menores sem conserto barato; ficam como próximo.
- A1-12 (Lojinha guarda só na memória quando o disco falha): espera a INA-F85.
- Cartão avisando que a fila de retomada estava ilegível (A1-06): só o `.bak` agora.

## Andamento
- Decisão: executoras em worktree isolado, não na mesma pasta — no SwiftPM o `swift test` de uma compila o módulo inteiro com o trabalho pela metade das outras — custo: diffs aplicados à mão na branch.
- Tarefa 7: feita (onda 1, commit 530f8f1, `swift test --filter "CalendarioDeDatasTests|LojinhaTests"` → 23 passaram)
- Tarefa 2: feita (onda 1, commit 4172f6c)
- Tarefa 3: feita (onda 1, commit 7299be1)
- Tarefa 5: feita (onda 1, commit 2363874)
- Tarefa 6: feita (onda 1, commit 7708d0f; vermelho do 29/02 conferido à parte, removendo a guarda)
- Conferência conjunta das 2, 3, 5, 6: `swift test --filter "RetomadaPorCotaTests|AgendaTests|ModeloDaAgendaTests|LinhaDoTempoDaAgendaTests|LeitorDeCotasTests|VigiaDeTravamentoTests|CoordenadorTests|ReacaoTests|HumorCom"` → 321 passaram; `swift build` ok
- Tarefa 1: feita (commit ed78416, 139 testes de cotas passaram)
- Decisão: Tarefa 4 (A1-05) não executada — a INA-F87 conserta a mesma causa (A2-3: fila em ordem no `ServidorDeSocket`) no mesmo arquivo; combinado com ela por mensagem — custo se errado: o A1-05 fica aberto até a F87 mergear.
- Tarefa 8: feita (contrato e desfecho no relatório de bugs)
