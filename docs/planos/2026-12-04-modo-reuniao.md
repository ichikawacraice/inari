# Modo reunião (INA-F49) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief do INA-F49 decide o comportamento; a única escolha aberta (que sinais usar) foi medida e está na seção "Medição".

**Objetivo:** com o operador numa chamada ou compartilhando a tela, a ilha fica discreta: não abre sozinha, não toca som, não mostra o texto dos cartões e a raposinha fica no repouso.
**Arquitetura:** um leitor no núcleo junta três sinais do macOS que não pedem permissão (câmera, microfone por processo, indicador de privacidade do Window Server); um detector puro decide o modo (com saída atrasada e o modo manual de 1 h); o `ModeloDoApp` lê a cada 2 s e corta abrir/som/título/raposinha num só lugar.
**Stack:** Swift 6, SwiftPM, macOS 15+, CoreMediaIO, CoreAudio, CoreGraphics, SwiftUI.
**Branch:** `f49-modo-reuniao` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Medição (04/12/2026, sem permissão de Gravação de Tela)

| Sinal | API | Resultado |
|---|---|---|
| Câmera | CMIO `kCMIODevicePropertyDeviceIsRunningSomewhere` em cada aparelho de `kCMIOHardwarePropertyDevices` | FaceTime aberto → true em ≤ 1 s |
| Microfone | CoreAudio `kAudioHardwarePropertyProcessObjectList` + `kAudioProcessPropertyIsRunningInput` + `kAudioProcessPropertyBundleID` | QuickTime gravando → `["com.apple.QuickTimePlayerX"]`; `afplay` tocando → `[]` |
| Indicador | `CGWindowListCopyWindowInfo(.optionOnScreenOnly)`: janela de dono `"Window Server"` com nome `"StatusIndicator"` | acende com gravação de tela, câmera e microfone; apaga 3–6 s depois. O nome chega mesmo sem permissão |

Custo por leitura: câmera ≈ 1 ms, processos de áudio ≈ 4,5 ms, janelas ≈ 2,2 ms → lendo a cada 2 s, < 0,5% de um núcleo.
Descartados: `kAudioDevicePropertyDeviceIsRunningSomewhere` (fone Bluetooth com entrada e saída liga só por tocar música), ScreenCaptureKit (pede Gravação de Tela), detecção por app (Zoom/Teams/Meet: lista que envelhece; câmera e microfone já cobrem).

## Restrições globais
- Nada de permissão nova do macOS (nem Gravação de Tela, nem Microfone, nem Câmera): só as APIs da tabela.
- Textos da interface em PT-BR; identificadores em português sem acento.
- Não mexer em `Sources/InariNucleo/Reacao.swift`, `GuardaRoupa.swift`, `CalendarioDeDatas.swift` (área do INA-F44).
- `IlhaView.swift` é arquivo comum: mudança pequena e localizada.

## Foco de revisão
- Reunião acaba com 3 avisos guardados → a ilha abre uma vez, sem som (nada de 3 "Tink").
- Fone Bluetooth tocando música, sem chamada → não entra no modo (microfone por processo, não por aparelho).
- Operador abre a ilha à mão no meio da reunião → vê o véu "N avisos escondidos", não o texto; "Mostrar" revela até fechar a ilha.
- Indicador apaga 3–6 s depois da câmera; detector espera 10 s de silêncio antes de sair → não pisca entra/sai.
- Ajuste automático desligado → só o botão manual liga o modo.

## Decisões assumidas
- *Assumida, a confirmar:* aprovação ou pergunta pendente há mais de **5 min** faz o ponto da pílula pulsar (a cada 30 s), sem som e sem abrir. Custo se errado: trocar uma constante.
- *Assumida, a confirmar:* ao sair do modo, a ilha abre **uma vez** (se houver aviso e "abrir sozinha" ligado) e **sem som**. Custo: um `if`.
- *Assumida, a confirmar:* o modo automático vem **ligado** por padrão. Custo: o operador desliga no ajuste.
- *Assumida, a confirmar:* qualquer processo usando o microfone conta (ditado do macOS, gravador de reunião também). O próprio Inari é ignorado pelo bundle id.
- *Assumida, a confirmar:* o botão manual liga por 1 h e, ligado, desliga ao tocar de novo; não desliga o automático (para isso há o ajuste).

## Tarefas

### Tarefa 1: detector do modo reunião (núcleo puro)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/ModoReuniao.swift`
- Teste: `Tests/InariNucleoTests/ModoReuniaoTests.swift`

**Interfaces:**
- Produz:
  - `public enum MotivoDaReuniao: String, Sendable, Equatable { case manual, camera, microfone, tela }` com `public var texto: String` → `"modo reunião"`, `"câmera ligada"`, `"microfone em uso"`, `"tela compartilhada"`.
  - `public struct SinaisDeReuniao: Sendable, Equatable { public var camera: Bool; public var microfone: [String]; public var indicador: Bool; public init(camera: Bool = false, microfone: [String] = [], indicador: Bool = false) }` (`microfone` = bundle ids dos processos gravando).
  - `public struct DetectorDeReuniao: Sendable` com `public static let saidaApos: TimeInterval = 10`, `public static let duracaoManual: TimeInterval = 3600`, `public static let esperaParaPulsar: TimeInterval = 300`, `public private(set) var manualAte: Date?`, `public init()`, `public mutating func ligarManual(em agora: Date)`, `public mutating func desligarManual()`, `public mutating func avaliar(_ sinais: SinaisDeReuniao, automatico: Bool, em agora: Date) -> MotivoDaReuniao?`.
  - `public func pedeAtencao(pedidosCriadosEm: [Date], em agora: Date) -> Bool` (função livre): algum pedido com `agora - criado >= esperaParaPulsar`.

Regras de `avaliar`, nesta ordem: manual vigente (`agora < manualAte`) → `.manual`; `automatico == false` → `nil`; motivo dos sinais (câmera → `.camera`; microfone não vazio → `.microfone`; indicador → `.tela`) → guarda `agora` e o motivo, devolve o motivo; sem sinal, mas o último sinal há menos de `saidaApos` → o último motivo; senão `nil`.

- [ ] **Passo 1: testes que falham** (`@Suite struct ModoReuniaoTests`, Swift Testing):
  - `semSinalNaoEntra`: `avaliar(SinaisDeReuniao(), automatico: true, em: t0) == nil`
  - `cameraEntraNaHora`: `camera: true` → `.camera`
  - `microfoneEIndicador`: `microfone: ["us.zoom.xos"]` → `.microfone`; só `indicador: true` → `.tela`; câmera + microfone → `.camera`
  - `saidaEsperaDezSegundos`: câmera em t0, sem sinal em t0+9 → `.camera`; sem sinal em t0+10 → `nil`
  - `automaticoDesligadoIgnoraSinais`: `camera: true, automatico: false` → `nil`
  - `manualDuraUmaHora`: `ligarManual(em: t0)`; sem sinal, automático desligado: t0+3599 → `.manual`; t0+3600 → `nil`; de novo `ligarManual(em: t0)` e `desligarManual()` → em t0+10 → `nil`
  - `pedeAtencaoDepoisDeCincoMinutos`: `[t0]` em t0+299 → false; em t0+300 → true; `[]` → false
- [ ] **Passo 2: ver falhar** — `swift test --filter ModoReuniaoTests` → FAIL, "cannot find 'DetectorDeReuniao'"
- [ ] **Passo 3: implementar** `ModoReuniao.swift` com as interfaces acima.
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS, 0 erros
- [ ] **Passo 5: commit** — `feat: detector do modo reunião (INA-F49)`

### Tarefa 2: leitor dos sinais do macOS

**Risco:** não
**Depende de:** Tarefa 1 (usa `SinaisDeReuniao`)
**Arquivos:**
- Criar: `Sources/InariNucleo/LeitorDeReuniao.swift`
- Teste: `Tests/InariNucleoTests/LeitorDeReuniaoTests.swift`

**Interfaces:**
- Consome: `SinaisDeReuniao` (Tarefa 1).
- Produz: `public enum LeitorDeReuniao` com
  - `public static func ler(ignorando: Set<String>) -> SinaisDeReuniao` — câmera; microfone = bundle ids dos processos com entrada ligada, menos os de `ignorando` (processo sem bundle id entra como `"?"`); indicador = `indicadorAceso(janelas na tela)`.
  - `public static func indicadorAceso(_ janelas: [[String: Any]]) -> Bool` — alguma janela com `kCGWindowOwnerName == donoDoIndicador` e `kCGWindowName == nomeDoIndicador`.
  - `static let donoDoIndicador = "Window Server"`, `static let nomeDoIndicador = "StatusIndicator"`.

APIs exatas: tabela "Medição" acima. Câmera: CMIO com escopo e elemento wildcard. Microfone: lista de processos de `kAudioObjectSystemObject`, filtro `kAudioProcessPropertyIsRunningInput != 0`. Falha de leitura (status ≠ noErr) conta como sinal desligado.

- [ ] **Passo 1: testes que falham**:
  - `indicadorDoWindowServerAcende`: `[[kCGWindowOwnerName as String: "Window Server", kCGWindowName as String: "StatusIndicator"]]` → true
  - `outrasJanelasNaoAcendem`: dono `"Window Server"` nome `"Menubar"` → false; dono `"Zoom"` nome `"StatusIndicator"` → false; sem nome → false; `[]` → false
  - `lerNaoTrava`: `LeitorDeReuniao.ler(ignorando: [])` devolve um valor (sem afirmar os campos: depende da máquina)
- [ ] **Passo 2: ver falhar** — `swift test --filter LeitorDeReuniaoTests` → FAIL, "cannot find 'LeitorDeReuniao'"
- [ ] **Passo 3: implementar** `LeitorDeReuniao.swift` (`import CoreAudio`, `import CoreMediaIO`, `import CoreGraphics`).
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS, 0 erros
- [ ] **Passo 5: commit** — `feat: leitor de câmera, microfone e indicador de tela (INA-F49)`

### Tarefa 3: ajuste "discreta em chamada"

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/AjustesDoInari.swift` (campo, `CodingKeys`, `init(from:)`, `encode`)
- Teste: `Tests/InariNucleoTests/AjustesDoInariTests.swift`

**Interfaces:**
- Produz: `public var reuniaoAutomatica = true` em `AjustesDoInari`, chave JSON `reuniaoAutomatica`.

- [ ] **Passo 1: teste que falha** — `reuniaoAutomaticaPadraoEVolta`: `decodificar("{}").reuniaoAutomatica == true`; com `false`, codificar e decodificar devolve `false`.
- [ ] **Passo 2: ver falhar** — `swift test --filter AjustesDoInariTests` → FAIL
- [ ] **Passo 3: implementar** o campo no padrão dos outros (`decodeIfPresent ?? p.reuniaoAutomatica`).
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS
- [ ] **Passo 5: commit** — `feat: ajuste do modo reunião automático (INA-F49)`

### Tarefa 4: a ilha obedece ao modo reunião

**Risco:** não
**Depende de:** Tarefas 1, 2, 3
**Arquivos:**
- Mudar: `Sources/Inari/ModeloDoApp.swift`
- Mudar: `Sources/Inari/Ilha/IlhaView.swift`
- Mudar: `Sources/Inari/Ilha/EstadoDaIlha.swift`
- Mudar: `Sources/Inari/Raposinha/RaposinhaView.swift`
- Mudar: `Sources/Inari/Telas/AjustesView.swift` (cartão "Ilha")
- Mudar: `Sources/Inari/Configuracoes/SecaoIlha.swift`
- Criar: `Sources/Inari/Ilha/VeuDaReuniao.swift`

**Interfaces:**
- Consome: `DetectorDeReuniao`, `MotivoDaReuniao`, `pedeAtencao`, `LeitorDeReuniao.ler(ignorando:)`, `AjustesDoInari.reuniaoAutomatica`.
- Produz (no `ModeloDoApp`):
  - `private(set) var reuniao: MotivoDaReuniao?`
  - `private(set) var pulsosDaReuniao = 0`
  - `func alternarReuniaoManual()` — com `detector.manualAte` vigente desliga, senão `ligarManual(em: Date())`; reavalia na hora com os últimos sinais lidos.
  - `static let passoDaReuniao: Duration = .seconds(2)`, `static let passoDoPulso: TimeInterval = 30`

- [ ] **Passo 1: `ModeloDoApp`** — em `iniciar()`, uma `Task` que a cada `passoDaReuniao` lê `LeitorDeReuniao.ler(ignorando:)` (com o `Bundle.main.bundleIdentifier`, se houver) fora do main actor (`Task.detached`), guarda os sinais e aplica `detector.avaliar(_, automatico: ajustes.reuniaoAutomatica, em: Date())` em `reuniao` (só atribui quando muda). Enquanto `reuniao != nil`, a cada `passoDoPulso` s, se `pedeAtencao(pedidosCriadosEm: criadaEm das pendências .permissao e .pergunta, em: agora)`, `pulsosDaReuniao += 1`.
- [ ] **Passo 2: um só portão** — `pedirParaAbrir(aba:)` começa com `guard reuniao == nil else { return }`. As três linhas `if ajustes.som { NSSound(named: "Tink")?.play() }` (linhas ~16, ~255, ~488) viram `tocarAviso()`, que toca só com `ajustes.som && reuniao == nil`. Saída do modo (`reuniao` de não-nil para nil): se `avisosNaTela > 0`, `pedirParaAbrir()` uma vez, sem som.
- [ ] **Passo 3: título escondido** — `tituloDaPilula` devolve `nil` com `reuniao != nil` (a pílula fica só com o ponto e o número; a largura encolhe sozinha porque já usa `tituloDaPilula`).
- [ ] **Passo 4: `IlhaView`** — (a) `DireitaDaPilula(gatilho: modelo.pedidosDeAbrir + modelo.pulsosDaReuniao, …)`; (b) `RaposinhaView(humor: $modelo.humor, quieta: modelo.reuniao != nil)`; (c) no `topo`, antes do `Spacer`, botão com `icone("video.slash", ativo: modelo.reuniao != nil)` que chama `modelo.alternarReuniaoManual()`, `accessibilityLabel` `"Modo reunião por 1 hora"` e `.help(modelo.reuniao?.texto ?? "Modo reunião por 1 hora")`; (d) em `blocos`, nas abas `.precisaDeVoce` e `.perguntas`: com `modelo.reuniao != nil && !estado.revelarNaReuniao`, desenha `VeuDaReuniao(motivo:avisos:aoMostrar:)` (com `.entrada(2, …)`) no lugar da lista; `aoMostrar` põe `estado.revelarNaReuniao = true`; (e) no `onChange(of: aberta)` existente, ao fechar: `estado.revelarNaReuniao = false`; (f) `textoDoEstado` na aba `.precisaDeVoce` com reunião: `"modo reunião"`.
- [ ] **Passo 5: `EstadoDaIlha`** — `var revelarNaReuniao = false`.
- [ ] **Passo 6: `VeuDaReuniao`** — `struct VeuDaReuniao: View { let motivo: MotivoDaReuniao; let avisos: Int; let aoMostrar: () -> Void }`: linha 1 `"Modo reunião · \(motivo.texto)"` (13 pt semibold, `Paleta.texto`); linha 2 `avisos == 0 ? "Nada esperando" : avisos == 1 ? "1 aviso escondido" : "\(avisos) avisos escondidos"` (12 pt, `Paleta.secundario`); botão `"Mostrar"` no estilo dos botões secundários dos cartões existentes.
- [ ] **Passo 7: `RaposinhaView`** — `var quieta = false`. Quieta: `dirigir()` não escolhe roteiro (a task passa a ter `id` que inclui `quieta`); a task do toque usa `id` com `humor.toque` e `quieta`, e quieta toca só o repouso (`Reacao.repouso`) em laço até ser cancelada, **sem** chamar `humor.animacaoTerminou()`; `efeitoDaCena` devolve `nil`. Com "Reduzir movimento", o quadro parado do repouso.
- [ ] **Passo 8: ajustes** — `AjustesView.cartaoDaIlha`: `linha("Discreta em chamada") { Chave(ligada: $modelo.ajustes.reuniaoAutomatica, rotulo: "Ficar discreta em chamada ou compartilhando a tela") }`. `SecaoIlha`: `Toggle("Discreta em chamada ou compartilhando a tela", isOn: $modelo.ajustes.reuniaoAutomatica)`.
- [ ] **Passo 9: ver passar** — `swift build` → 0 erros; `swift test --filter PilulaFechadaTests` → PASS
- [ ] **Passo 10: commit** — `feat: ilha discreta em chamada ou tela compartilhada (INA-F49)`

### Tarefa 5: documentação

**Risco:** não
**Depende de:** Tarefa 4
**Arquivos:**
- Mudar: `docs/contratos.md` (seção nova `## Modo reunião (INA-F49)`: sinais, regras de entrada/saída, o que muda na ilha)
- Criar: `docs/adr/2026-12-04-sinais-do-modo-reuniao.md` (pela skill `orquestracao:adr`)

- [ ] **Passo 1:** escrever as duas peças a partir da tabela "Medição" e das regras acima.
- [ ] **Passo 2: commit** — `docs: contrato e ADR do modo reunião (INA-F49)`

## Ondas
Onda 1: Tarefas 1, 3
Onda 2: Tarefa 2
Onda 3: Tarefa 4
Onda 4: Tarefa 5

## Prova real (dona, com a vez da orquestradora)
1. `scripts/montar-app.sh`, abrir o build.
2. Abrir o FaceTime (câmera liga) → pílula sem título; mandar um aviso de teste → não abre, sem som, raposinha quieta.
3. Gravar a tela (`screencapture -v`) sem câmera → mesmo efeito (motivo "tela compartilhada").
4. Fechar → em ≤ 12 s a ilha abre uma vez, sem som.
5. `scripts/voltar-para-develop.sh` e avisar.

## Andamento
- Decisão: Tarefas 1 e 2 numa só executora, em sequência; a 3 feita pela coordenadora — tarefas pequenas, mandar custa mais que fazer — custo se errado: nenhum.
- Tarefa 1: feita (commit 92cbd7f, `swift test --filter ModoReuniaoTests` → 8 passando)
- Tarefa 2: feita (commit a1d0ff5, `swift test --filter LeitorDeReuniaoTests` → 3 passando)
- Tarefa 3: feita (commit 3b90c8b, `swift test --filter AjustesDoInariTests` → verde; 22/22 nas três suítes, `swift build` ok)
- Tarefa 5 adiantada: contrato e ADR escritos antes da Tarefa 4 (conteúdo já decidido pela medição).
- Tarefa 4: feita (commit 7f3f9b8, `swift build` ok, `swift test` → 816 passando, `scripts/montar-app.sh` ok)
- Decisão (executora): o laço espera 2 s antes da primeira leitura; na aba Perguntas o véu conta `perguntas.abertas`; o pulso começa no primeiro passo com pedido de 5 min — custo se errado: ajuste de uma linha.
- Prova real (22:54–22:57 SP, vez dada pela orquestradora): Meet no Chrome e gravação de tela; detalhes no ADR. Teams não instalado; compartilhar aba do Chrome sem câmera/microfone não medido.
- Tarefa 5: feita (contrato e ADR; ADR com a medição do Meet/Teams)

## Ajuste: só a tela compartilhada liga o modo (decisão do operador, 04/12 ~23:00 SP)

Operador, repassado pela orquestradora: "o modo reunião só ativa se compartilhar a tela … só a camera estando ativa não precisa esconder nada".

Medição (23:01 SP, app de teste sem permissão): o indicador `StatusIndicator` e o item extra do Control Center (48×30) aparecem **iguais** com câmera sozinha e com gravação de tela — não separam. `SLSIsScreenWatcherPresent()` (SkyLight, privada, via `dlsym`) dá `true` só com captura de tela: câmera sozinha → false; gravação → true; câmera + gravação → true; < 0,01 ms por leitura.

Tarefa A (Risco: não) — `Sources/InariNucleo/ModoReuniao.swift`, `Sources/InariNucleo/LeitorDeReuniao.swift`, testes de ambos, `Sources/Inari/ModeloDoApp.swift`, `Sources/Inari/Telas/AjustesView.swift`, `Sources/Inari/Configuracoes/SecaoIlha.swift`:
- `MotivoDaReuniao`: só `.manual` e `.tela`.
- `SinaisDeReuniao`: só `telaCompartilhada: Bool` (`init(telaCompartilhada: Bool = false)`).
- `LeitorDeReuniao.ler() -> SinaisDeReuniao`: `SLSIsScreenWatcherPresent` resolvido uma vez por `dlsym`; símbolo ausente → reserva `indicadorAceso(janelas)` (exagera para o lado discreto). Sai o código de câmera e microfone.
- Ajuste: texto "Discreta ao compartilhar a tela" (chave `reuniaoAutomatica` igual).
- Testes: `ModoReuniaoTests` com `telaCompartilhada`; `LeitorDeReuniaoTests` mantém `indicadorAceso` e `lerNaoTrava`.
Tarefa B — ADR novo `docs/adr/2026-12-04-modo-reuniao-so-com-tela-compartilhada.md` que substitui o anterior (no antigo só muda o Status); contrato.
Prova: Meet com câmera sem compartilhar → ilha normal; gravação de tela → discreta.

### Andamento do ajuste
- Medição (04/12/2026, 23:06 SP): `SLSIsScreenWatcherPresent` acende com tela inteira **e** com uma janela só (captura ScreenCaptureKit). Nenhuma outra fonte sem permissão separa os dois (notificações do SkyLight, indicador, lista de janelas). Aba do Chrome: não medida.
- Decisão: sem o símbolo, o automático desliga e o ajuste mostra "indisponível nesta versão do macOS"; o indicador saiu da reserva (acende com a câmera) — pedido da orquestradora em nome do operador.
- Decisão: janela compartilhada também deixa a ilha discreta — INA-Q58, *assumida, a confirmar* — o erro é para o lado discreto — custo se errado: a ilha esconde sem precisar ao compartilhar uma janela.
- Prova (23:2x SP, com a vez): gravando a tela inteira, pergunta nova não mostrou título na pílula; 14 s depois, outra mostrou "2 perguntas pendentes". Gate: 837 testes, build, montar-app.
