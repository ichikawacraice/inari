# Tocando agora: música na ilha e raposinha dançando (INA-F53) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief do INA-F53 fixa o que se constrói (capa, título, artista, tocar/pausar e próxima; barrinhas na pílula; fone e dança; 10 s de pausa; ajuste ligado). O que ficou aberto está em "Decisões assumidas"; o caminho de leitura, medido, vai no ADR.

**Objetivo:** com música tocando (Music, Spotify ou navegador), a ilha mostra capa, título, artista e os controles tocar/pausar e próxima; a pílula fechada ganha barrinhas; a raposinha põe o fone e dança.
**Arquitetura:** um processo filho `/usr/bin/perl` carrega a nossa `libInariMidia.dylib`, que lê o "tocando agora" do MediaRemote a cada 1 s e escreve uma linha JSON por mudança no stdout. O núcleo decodifica a linha (`LeituraDaMidia`), decide o que mostrar com histerese (`DetectorDeMusica`) e o humor ganha a base `.dancarComMusica`. Os comandos vão direto do app por `MRMediaRemoteSendCommand`. Se o processo não sobe, as notificações distribuídas do Music e do Spotify servem de reserva (sem capa).
**Stack:** Swift 6, SwiftPM (alvo C/ObjC novo), SwiftUI, Foundation `Process`, `DistributedNotificationCenter`.
**Branch:** `f53-tocando-agora` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Medição (04/12/2026, macOS 26.5.2, máquina do operador)

Detalhe no ADR `docs/adr/2026-12-04-tocando-agora-pelo-perl.md`. Resumo:

| Caminho | Lê | Medido |
|---|---|---|
| `MRMediaRemoteGetNowPlayingInfo` no próprio processo | nada | dicionário vazio, pid 0, com um tocador tocando |
| o mesmo dentro de `/usr/bin/perl` (dylib carregada por `DynaLoader`) | título, artista, duração, taxa, pid, id | 0,29 s de relógio por chamada avulsa; tocador próprio e aba do navegador (Chromium do app do Claude) |
| `MRMediaRemoteSendCommand` no próprio processo | — | tocar/pausar e próxima chegaram ao tocador e ao `nexttrack` da página |
| `com.apple.Music.playerInfo` / `com.spotify.client.PlaybackStateChanged` | título, artista, estado | não medido: Music sem tocar (controle bloqueado por política), Spotify não instalado |

## Restrições globais

- macOS 15+, Swift 6, sem Xcode: só `swift build`/`swift test`/scripts.
- Nenhuma permissão nova (nem Automação, nem Acessibilidade, nem Gravação de Tela).
- Textos da interface em PT-BR; identificadores em português sem acento.
- Sem rede: a capa vem só do MediaRemote; sem capa, o ícone do app que toca.
- O dylib e o script não guardam nada em disco.

## Foco de revisão

- Processo perl morre ou trava → o app não pode ficar com fone e barrinhas para sempre (`DetectorDeMusica` com faixa nil some o cartão e solta o fone em 10 s). Teste na Tarefa 1.
- App do Inari fecha → o perl filho não pode ficar órfão (sai no EOF do stdin). Teste na Tarefa 3.
- Ajuste desligado → nenhum processo perl vivo e a ilha sem nada de música. Teste na Tarefa 1 (detector) e conferência na prova.
- Pausa curta (< 10 s) não tira o fone; troca de faixa (mesmo tocando) não pisca o cartão. Teste na Tarefa 1.
- Capa grande (> 1 MB) não vai para o pipe. Teste na Tarefa 1 (decodificador) e constante na Tarefa 3.

## Decisões assumidas

- *Assumida, a confirmar:* o ajuste "Mostrar a música tocando" vem **ligado** (brief). Custo se errado: um toque no ajuste.
- *Assumida, a confirmar:* a música vence `digitando`, `triste`, `dormindo` e `repouso`, e perde para `ampulheta` e `ouvindo` (pedem o operador). Custo: com Claude trabalhando ela dança em vez de digitar.
- *Assumida, a confirmar:* o cartão da música fica no topo da aba "Precisa de você", acima dos avisos; some no véu do modo reunião (já é parte da lista).
- *Assumida, a confirmar:* pausada, a faixa fica no cartão por 5 min (para retomar pela ilha); o fone sai em 10 s; as barrinhas só com a música tocando.
- *Assumida, a confirmar:* ritmo fixo da sequência `dancinha` do kit (160 ms por quadro); notas musicais a cada volta de ~13 s. Sem BPM, sem sincronia inventada.
- O caminho do perl usa uma brecha (o MediaRemote confia em binário da Apple) que a Apple pode fechar. Mitigação: reserva pelas notificações do Music/Spotify; o ADR registra.

## Mapa de arquivos

- `Sources/InariNucleo/TocandoAgora.swift` (novo): `FaixaTocando`, `LeituraDaMidia`, `SituacaoDaMusica`, `DetectorDeMusica`.
- `Sources/InariNucleo/Reacao.swift` (muda): reação `.dancarComMusica` e `HumorDaRaposinha.musicaMudou(dancando:)`.
- `Sources/InariMidia/InariMidia.m` + `Sources/InariMidia/include/InariMidia.h` (novos): o laço que roda dentro do perl.
- `Sources/InariNucleo/ProcessoDaMidia.swift` (novo): sobe o perl, lê as linhas, reinicia; `ComandoDeMidia`.
- `Package.swift`, `scripts/montar-app.sh` (mudam): alvo e produto `InariMidia`, cópia e assinatura do dylib.
- `Sources/Inari/ModeloDaMusica.swift` (novo): estado observável da música no app.
- `Sources/InariNucleo/AjustesDoInari.swift`, `Sources/Inari/ModeloDoApp.swift`, `Sources/Inari/Telas/AjustesView.swift`, `Sources/Inari/Configuracoes/SecaoIlha.swift` (mudam): ajuste e ligação.
- `Sources/InariNucleo/GeometriaDaIlha.swift`, `Sources/Inari/Ilha/IlhaView.swift` (mudam), `Sources/Inari/Ilha/CartaoDaMusica.swift` (novo): barrinhas e cartão.
- Docs: ADR, `docs/contratos.md` (seção "Tocando agora"), `docs/raposinha/biblia.md` (linha da música).

### Tarefa 1: tipos e detector da música (núcleo)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/TocandoAgora.swift`
- Teste: `Tests/InariNucleoTests/TocandoAgoraTests.swift`

**Interfaces:**
- Produz:
  - `public struct FaixaTocando: Sendable, Equatable { public var titulo: String; public var artista: String; public var album: String; public var tocando: Bool; public var pid: Int32; public var id: String; public var capa: Data? }` com `init` público de todos os campos (padrões: `album: ""`, `pid: 0`, `id: ""`, `capa: nil`).
  - `public enum LeituraDaMidia`:
    - `public static let capaMaxima = 1_000_000` (bytes)
    - `public static func decodificar(_ linha: Data) throws -> FaixaTocando?` — JSON `{"titulo","artista","album","tocando","pid","id","capa"}`; `capa` em base64, opcional; `{}` → `nil`; título e artista vazios → `nil`; capa acima de `capaMaxima` → `capa = nil`; JSON inválido → `throw`.
    - `public static func deNotificacao(_ info: [AnyHashable: Any]) -> FaixaTocando?` — chaves `Name`, `Artist`, `Album`, `Player State` (`"Playing"` → tocando; `"Paused"` → pausada; `"Stopped"` ou ausente → `nil`), `Track ID` ou `PersistentID` → `id`; pid 0, capa nil.
  - `public struct SituacaoDaMusica: Sendable, Equatable { public var faixa: FaixaTocando?; public var tocando: Bool; public var dancando: Bool; public static let nada }`
  - `public struct DetectorDeMusica: Sendable { public static let saidaDoFone: TimeInterval = 10; public static let pausadaNoCartao: TimeInterval = 300; public init(); public mutating func avaliar(_ faixa: FaixaTocando?, ligado: Bool, em agora: Date) -> SituacaoDaMusica }`

- [ ] **Passo 1: testes que falham** (Swift Testing, suíte `TocandoAgoraTests`):
  - `decodificaLinhaCompleta`: a linha `{"titulo":"Faixa","artista":"Banda","album":"Disco","tocando":true,"pid":42,"id":"x1","capa":"AQID"}` → `FaixaTocando(titulo: "Faixa", artista: "Banda", album: "Disco", tocando: true, pid: 42, id: "x1", capa: Data([1,2,3]))`.
  - `linhaVaziaENadaTocando`: `{}` → `nil`; `{"titulo":"","artista":""}` → `nil`.
  - `linhaInvalidaLanca`: `oi` → `#expect(throws:)`.
  - `capaGrandeDemaisCai`: linha com `capa` de `capaMaxima + 1` bytes em base64 → faixa com `capa == nil`.
  - `notificacaoDoSpotify`: `["Name": "A", "Artist": "B", "Album": "C", "Player State": "Paused", "Track ID": "spotify:track:1"]` → tocando `false`, id `"spotify:track:1"`; `"Player State": "Stopped"` → `nil`.
  - `tocandoLigaTudo`: faixa tocando → `faixa != nil, tocando, dancando`.
  - `desligadoNaoMostraNada`: faixa tocando com `ligado: false` → `.nada`.
  - `pausaCurtaMantemOFone`: tocando em t0; pausada em t0+5 → `dancando == true, tocando == false, faixa != nil`; pausada em t0+11 → `dancando == false, faixa != nil`; pausada em t0+301 → `faixa == nil`.
  - `trocaDeFaixaNaoPisca`: tocando "A" em t0, tocando "B" (outro id) em t0+1 → `faixa?.titulo == "B"`, `tocando`, `dancando`.
  - `fonteSumiuSoltaOCartaoNaHora`: tocando em t0; `nil` em t0+1 → `faixa == nil, tocando == false, dancando == true`; `nil` em t0+11 → `.nada`.
- [ ] **Passo 2: ver falhar** — `swift test --filter TocandoAgoraTests` → esperado: erro de compilação, `FaixaTocando` não existe.
- [ ] **Passo 3: implementar** em `TocandoAgora.swift`. O detector guarda o instante do último "tocando"; `dancando` vale enquanto `agora - ultimoTocando < saidaDoFone`; a faixa pausada aparece enquanto `agora - ultimoTocando < pausadaNoCartao` (faixa pausada que nunca tocou desde que o detector nasceu conta do primeiro instante em que foi vista).
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS, 0 erros.
- [ ] **Passo 5: commit** — `feat: tipos e detector do tocando agora (INA-F53)`

### Tarefa 2: raposinha dança com a música (humor)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/Reacao.swift`
- Teste: `Tests/InariNucleoTests/HumorComMusicaTests.swift` (novo); rodar também `ReacaoTests`, `HumorComRoteiroTests`, `DiretorDaRaposinhaTests`.

**Interfaces:**
- Produz:
  - `Reacao.dancarComMusica` (novo caso). `fontes`: `[FonteDeReacao(sequencia: "dancinha", duracaoAlvo: Reacao.duracaoDaDancaComMusica), reservaParada]`; `public static let duracaoDaDancaComMusica: TimeInterval = 12.8` (10 voltas de 1,28 s). Nos outros `switch` do arquivo, siga `.dancinha`.
  - `HumorDaRaposinha.musicaMudou(dancando: Bool)` — público, mutating.
  - Prioridade em `baseSemSono`: `esperando` → `.ampulheta`; `haPendencia` → `.ouvindo`; **música** → `.dancarComMusica`; sessões → `.digitando`; cota → `.triste`; senão `.repouso`.
  - `pecasVisiveis`: com a música dançando e fora do sono, `RegrasDeEncaixe.vestindo(.fone, sobre: pecas)`, a não ser que o look já tenha `ehFone` (aí fica o look). A cena de roteiro segue valendo por cima, como hoje.
  - Em `voltarAoRepouso`, quando `atual` volta para a base `.dancarComMusica`: `repeticao += 1` (a tela reinicia a sequência) e dispara o efeito `.notas` (`ToqueDeEfeito` com `numero` + 1). Ao entrar na base também dispara `.notas`.

- [ ] **Passo 1: testes que falham** (suíte `HumorComMusicaTests`):
  - `musicaPoeOFoneEDanca`: humor novo, `musicaMudou(dancando: true)` → `reacao == .dancarComMusica`, `pecasVisiveis.contains(.fone)`, `efeito?.efeito == .notas`.
  - `fimDaVoltaRecomecaComNotas`: depois de `musicaMudou(true)`, guardar `toque` e `efeito?.numero`; `animacaoTerminou()` → `reacao == .dancarComMusica`, `toque != anterior`, `efeito?.numero == anterior + 1`.
  - `pararTiraOFone`: `musicaMudou(true)`, `musicaMudou(false)` → `reacao == .repouso`, `!pecasVisiveis.contains(.fone)`.
  - `pendenciaVenceAMusica`: `musicaMudou(true)`, `pendenciasMudaram(para: 1)` → `reacao == .ouvindo`; `pendenciasMudaram(para: 0)` → `.dancarComMusica`.
  - `musicaVenceDigitando`: `sinal(.pedidoEnviado("s1"), em: agora)`, `musicaMudou(true)` → `.dancarComMusica`.
  - `lookComFoneDeGatinhoFica`: `vestirLook` com `.foneDeGatinho`, `musicaMudou(true)` → `pecasVisiveis` contém `.foneDeGatinho` e não `.fone`.
  - `fonteDaDancaComMusica`: `Reacao.dancarComMusica.fontes.first` é a sequência `dancinha` com `duracaoAlvo == 12.8`.
- [ ] **Passo 2: ver falhar** — `swift test --filter HumorComMusicaTests` → compilação falha, `musicaMudou` não existe.
- [ ] **Passo 3: implementar** em `Reacao.swift` (veja `LookDoDia` em `GuardaRoupa.swift` para montar o look do teste).
- [ ] **Passo 4: ver passar** — `swift test --filter "HumorComMusicaTests|ReacaoTests|HumorComRoteiroTests|DiretorDaRaposinhaTests"` + `swift build` → PASS.
- [ ] **Passo 5: commit** — `feat: raposinha põe o fone e dança com a música (INA-F53)`

### Tarefa 3: adaptador dentro do perl, processo e comandos

**Risco:** não (o diff do item inteiro passa de 400 linhas: revisão no fim, pela `orquestracao:revisar`)
**Depende de:** Tarefa 1
**Arquivos:**
- Criar: `Sources/InariMidia/InariMidia.m`, `Sources/InariMidia/include/InariMidia.h`, `Sources/InariNucleo/ProcessoDaMidia.swift`
- Mudar: `Package.swift`, `scripts/montar-app.sh`
- Teste: `Tests/InariNucleoTests/ProcessoDaMidiaTests.swift`

**Interfaces:**
- Consome: `LeituraDaMidia.decodificar(_:)`, `LeituraDaMidia.capaMaxima`, `FaixaTocando`.
- Produz:
  - `Package.swift`: `products: [.library(name: "InariMidia", type: .dynamic, targets: ["InariMidia"])]` e `.target(name: "InariMidia", linkerSettings: [.linkedFramework("Foundation")])`. Ninguém depende dele em Swift (é carregado pelo perl). Os produtos executáveis seguem sendo construídos como hoje (confira que `swift build -c release` ainda gera `Inari`, `inari-hook`, `inari-cofre`).
  - C: `void inari_midia_rodar(void *perl, void *cv);` — assinatura de XSUB, ignora os argumentos. Carrega `MediaRemote` por `dlopen`, e a cada 1 s chama `MRMediaRemoteGetNowPlayingInfo`, `MRMediaRemoteGetNowPlayingApplicationIsPlaying` e `MRMediaRemoteGetNowPlayingApplicationPID` (espera de no máximo 2 s por resposta). Monta `{"titulo","artista","album","tocando","pid","id"}` com `NSJSONSerialization` (chaves `kMRMediaRemoteNowPlayingInfoTitle`, `…Artist`, `…Album`, `…ContentItemIdentifier`, `…ArtworkData`); sem título nem artista escreve `{}`. Escreve a linha só quando muda; a primeira sempre. `capa` (base64 de `…ArtworkData`) só vai quando o `id` mudou desde a última capa enviada e o dado tem até 1 000 000 bytes. `fflush` a cada linha. Uma thread lê o stdin e chama `exit(0)` no EOF (o app fechou).
  - `public enum ScriptDaMidia { public static let perl = "/usr/bin/perl"; public static let codigo: String }` — o script do `-e`: `use DynaLoader; my $l = DynaLoader::dl_load_file($ARGV[0], 0) or die; my $s = DynaLoader::dl_find_symbol($l, "inari_midia_rodar") or die; DynaLoader::dl_install_xsub("main::rodar", $s); rodar();`
  - `public final class ProcessoDaMidia: @unchecked Sendable` — `public init(dylib: URL)`; `public func faixas() -> AsyncStream<FaixaTocando?>` (cada linha decodificada; linha inválida é ignorada; quando a faixa nova tem o mesmo `id` da anterior e `capa == nil`, herda a capa anterior); `public func parar()`. Reinicia o perl 5 s depois de ele sair; depois de 3 saídas seguidas sem nenhuma linha válida, termina o stream (o chamador passa para a reserva). O stdin do filho é um `Pipe` que o processo do app segura aberto.
  - `public enum ComandoDeMidia: UInt32, Sendable { case tocarPausar = 2, proxima = 4; @discardableResult public func enviar() -> Bool }` — `dlopen` do MediaRemote e `MRMediaRemoteSendCommand(valor, nil)`.
  - `scripts/montar-app.sh`: depois do `swift build -c release`, `swift build -c release --product InariMidia`; copiar `"$produtos/libInariMidia.dylib"` para `"$app/Contents/Helpers/libInariMidia.dylib"`; assinar com a mesma identidade antes do app (junto do `inari-hook`).

- [ ] **Passo 1: testes que falham** (suíte `ProcessoDaMidiaTests`; localizar o dylib em `<pasta do bundle de teste>/../libInariMidia.dylib` — o `swift build` o põe em `.build/debug/`; sem o arquivo, o teste falha com mensagem dizendo para rodar `swift build --product InariMidia`):
  - `primeiraLinhaChegaSemMusica`: `ProcessoDaMidia(dylib:)`, ler o primeiro valor de `faixas()` com prazo de 10 s → recebe um valor (nil ou faixa, conforme a máquina); nunca o prazo estourado.
  - `pararEncerraOStream`: depois da primeira linha, `parar()` → o `for await` termina em até 5 s e o processo perl não está mais vivo (`kill(pid, 0) != 0`; exponha `var pidAtual: Int32?` interno para o teste).
  - `scriptCarregaOSimbolo`: `ScriptDaMidia.codigo` contém `inari_midia_rodar`.
- [ ] **Passo 2: ver falhar** — `swift build --product InariMidia; swift test --filter ProcessoDaMidiaTests` → falha de compilação (`ProcessoDaMidia` não existe).
- [ ] **Passo 3: implementar** os arquivos acima. Prazo por evento: o teste espera com `withThrowingTaskGroup` e uma tarefa de prazo, nunca `sleep` solto.
- [ ] **Passo 4: ver passar** — `swift build --product InariMidia && swift test --filter ProcessoDaMidiaTests` + `swift build` + `scripts/montar-app.sh` (confere `build/Inari.app/Contents/Helpers/libInariMidia.dylib` e `codesign --verify --strict`) → PASS.
- [ ] **Passo 5: commit** — `feat: leitor do tocando agora pelo perl e comandos de mídia (INA-F53)`

### Tarefa 4: modelo da música no app e ajuste

**Risco:** não
**Depende de:** Tarefas 1, 2, 3
**Arquivos:**
- Criar: `Sources/Inari/ModeloDaMusica.swift`
- Mudar: `Sources/InariNucleo/AjustesDoInari.swift`, `Sources/Inari/ModeloDoApp.swift`, `Sources/Inari/Telas/AjustesView.swift`, `Sources/Inari/Configuracoes/SecaoIlha.swift`
- Teste: `Tests/InariNucleoTests/AjustesDoInariTests.swift`

**Interfaces:**
- Consome: `ProcessoDaMidia`, `ComandoDeMidia`, `DetectorDeMusica`, `LeituraDaMidia.deNotificacao`, `HumorDaRaposinha.musicaMudou(dancando:)`.
- Produz:
  - `AjustesDoInari.musica: Bool = true`, com chave `musica` no `CodingKeys`, `init(from:)` e `encode(to:)` (ausente → `true`).
  - `@MainActor @Observable final class ModeloDaMusica`:
    - `private(set) var situacao: SituacaoDaMusica = .nada`
    - `var capa: NSImage?` (da `situacao.faixa?.capa`; sem capa, `nil`) e `var app: NSRunningApplication?` (pelo `faixa.pid`; `nil` com pid 0) — calculados, sem guardar.
    - `var aoMudarDanca: (Bool) -> Void = { _ in }` (chamado só quando `dancando` muda).
    - `func ligar(_ sim: Bool)` — ligado: sobe `ProcessoDaMidia(dylib:)` com `Bundle.main.bundleURL/Contents/Helpers/libInariMidia.dylib`; sem o arquivo (rodando por `swift run`), procura em `Bundle.main.executableURL/../libInariMidia.dylib`; sem nenhum, vai direto para a reserva. Desligado: `parar()`, tira os observadores e põe `situacao = .nada` (e avisa `aoMudarDanca(false)` se dançava). Ligar duas vezes não sobe dois processos.
    - Reserva: observa `com.apple.Music.playerInfo` e `com.spotify.client.PlaybackStateChanged` no `DistributedNotificationCenter.default()` e usa `deNotificacao`; só vale quando o stream do processo terminou.
    - Reavalia o detector a cada leitura e num relógio de 1 s enquanto `situacao != .nada` (histerese de 10 s / 5 min).
    - `func tocarPausar()` e `func proxima()` → `ComandoDeMidia.tocarPausar.enviar()` / `.proxima.enviar()`.
  - `ModeloDoApp`: `let musica = ModeloDaMusica()`; no início (onde hoje sobe a leitura da reunião) `musica.aoMudarDanca = { [weak self] in self?.humor.musicaMudou(dancando: $0) }` e `musica.ligar(ajustes.musica)`; no `didSet` de `ajustes`, se `musica` mudou, `musica.ligar(ajustes.musica)`. Mudança pequena: o arquivo é comum.
  - Ajuste na interface, texto exato: `AjustesView` — `linha("Música tocando") { Chave(ligada: $modelo.ajustes.musica, rotulo: "Mostrar a música tocando na ilha") }` depois de "Discreta em chamada"; `SecaoIlha` — `Toggle("Mostrar a música tocando", isOn: $modelo.ajustes.musica)`.

- [ ] **Passo 1: teste que falha** — em `AjustesDoInariTests`: `musicaVemLigadaEAusenteVaiParaOPadrao`: `AjustesDoInari().musica == true`; decodificar `{}` → `musica == true`; ida e volta com `musica = false` → `false`.
- [ ] **Passo 2: ver falhar** — `swift test --filter AjustesDoInariTests` → compilação falha.
- [ ] **Passo 3: implementar** o ajuste, o `ModeloDaMusica` e as ligações.
- [ ] **Passo 4: ver passar** — `swift test --filter AjustesDoInariTests` + `swift build` → PASS.
- [ ] **Passo 5: commit** — `feat: modelo da música no app e ajuste para ligar (INA-F53)`

### Tarefa 5: barrinhas na pílula e cartão na ilha aberta

**Risco:** não
**Depende de:** Tarefa 4
**Arquivos:**
- Criar: `Sources/Inari/Ilha/CartaoDaMusica.swift`
- Mudar: `Sources/InariNucleo/GeometriaDaIlha.swift`, `Sources/Inari/Ilha/IlhaView.swift`, `Sources/Inari/ModeloDoApp.swift` (só `larguraDaPilula`)
- Teste: `Tests/InariNucleoTests/GeometriaDaIlhaTests.swift`, `Tests/InariTests/PilulaFechadaTests.swift`

**Interfaces:**
- Consome: `ModeloDoApp.musica` (`situacao`, `capa`, `app`, `tocarPausar()`, `proxima()`).
- Produz:
  - `larguraFechada(comAviso:comCota:comSelo:comMusica: Bool = false)` e a versão com título ganham `comMusica` (conta como mais um elemento; na conta do título, `direitaDaMusica: CGFloat = 26`).
  - `ModeloDoApp.larguraDaPilula` passa `comMusica: musica.situacao.tocando`.
  - `DireitaDaPilula` ganha `var musica = false` (logo depois de `avisos` na ordem dos parâmetros); com ela, `BarrinhasDeMusica(reduzirMovimento:)` é o **primeiro** item do `HStack` depois do título (antes do sino): 3 barras de 2,5 pt de largura, até 12 pt de altura, cor `Paleta.secundario`, alturas animando em fases diferentes (~0,9 s por ciclo); com "Reduzir movimento", paradas em alturas fixas. `accessibilityLabel("Música tocando")`. A condição que mostra a `DireitaDaPilula` em `IlhaView` passa a incluir `modelo.musica.situacao.tocando`.
  - `CartaoDaMusica(faixa: FaixaTocando, capa: NSImage?, icone: NSImage?, aoTocarPausar: () -> Void, aoProxima: () -> Void)`: linha com capa 40×40 (cantos 8; sem capa, o ícone do app; sem os dois, `music.note` em `Paleta.secundario`), título (13, semibold, `Paleta.texto`, 1 linha) e artista (12, `Paleta.secundario`, 1 linha), e à direita os botões `pause.fill`/`play.fill` (conforme `faixa.tocando`) e `forward.fill`, 30×30, `.plain`, com `accessibilityLabel` "Pausar"/"Tocar" e "Próxima". Fundo no estilo dos cartões da lista (siga o fundo usado pelos cartões de aviso em `IlhaView`).
  - Em `IlhaView.avisos`, o cartão entra como primeiro bloco quando `modelo.musica.situacao.faixa != nil` (fica dentro do véu da reunião porque o véu substitui `avisos`).

- [ ] **Passo 1: testes que falham**:
  - `GeometriaDaIlhaTests.musicaContaComoElemento`: `larguraFechada(comAviso: true, comCota: false, comMusica: true) == larguraFechada(comAviso: true, comCota: true)`; `larguraFechada(comAviso: false, comCota: false, comMusica: true) == MedidasDaIlha.larguraFechada`.
  - `PilulaFechadaTests.barrinhasFicamDentroDaPilula`: no mesmo arranjo de `anelDeCotaFicaDentroDaPilula`, `DireitaDaPilula(titulo: nil, avisos: 1, musica: true, cota: cota, …)` com a largura de `larguraFechada(comAviso: true, comCota: true, comMusica: true)` → nenhum pixel claro fora da pílula (copie a forma de conferir do teste existente).
- [ ] **Passo 2: ver falhar** — `swift test --filter "GeometriaDaIlhaTests|PilulaFechadaTests"` → compilação falha.
- [ ] **Passo 3: implementar**.
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS.
- [ ] **Passo 5: commit** — `feat: barrinhas na pílula e cartão da música na ilha (INA-F53)`

### Tarefa 6: docs (a dona escreve)

**Risco:** não
**Depende de:** Tarefas 1–5
**Arquivos:**
- Criar: `docs/adr/2026-12-04-tocando-agora-pelo-perl.md`
- Mudar: `docs/contratos.md` (seção "Tocando agora": linha JSON, comandos, reserva, ajuste), `docs/raposinha/biblia.md` (base `.dancarComMusica`)

- [ ] **Passo 1:** escrever os três; commit `docs: ADR e contrato do tocando agora (INA-F53)`.

## Ondas

- Onda 1: Tarefas 1, 2
- Onda 2: Tarefa 3
- Onda 3: Tarefa 4
- Onda 4: Tarefa 5
- Onda 5: Tarefa 6, depois gate (`swift test` + `swift build` + `scripts/montar-app.sh`) e a prova no app (pedir a vez à orquestradora).

## Andamento

- [ ] Onda 1
- [ ] Onda 2
- [ ] Onda 3
- [ ] Onda 4
- [ ] Onda 5
