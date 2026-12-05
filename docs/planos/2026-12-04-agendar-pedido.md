# Agendar um pedido para uma sessão (INA-F57) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief fixa a proposta (aba na ilha, destino, hora ou cota, lista com cancelar, envio ao voltar, arquivo atômico); a medição abaixo fixa como criar a sessão nova.

**Objetivo:** o operador deixa um pedido para rodar mais tarde (numa hora ou "quando a cota renovar"), para uma sessão existente ou uma sessão nova num projeto; o Inari envia na hora, ou ao voltar se o Mac dormia ou o Inari estava fechado.
**Arquitetura:** o núcleo ganha a `Agenda` pura (relógio injetado) e as leituras das sessões e pastas recentes. O app ganha o `ModeloDaAgenda` (relógio, disco, envio em série), o `CriadorDeSessaoDoClaude` (Acessibilidade: tela de sessão nova, pasta, `Prompt`, `Enviar`) e reaproveita o `EnviadorDoClaude` da F47 para sessão existente. A ilha ganha a aba "Agendados" e um cartão de resultado em "Precisa de você".
**Stack:** Swift 6, SwiftPM, swift-testing, SwiftUI, ApplicationServices (AXUIElement).
**Branch:** `f57-agendar-pedido` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Medição (04/12/2026 ~23:50 SP, app do Claude atual)

- `claude://code/new?source=desktop_action` (aberto com `activates = false`) mostra em ~2 s a tela de sessão nova: `AXWebArea.AXURL = https://claude.ai/epitaxy` (sem id), um `AXTextArea` `Prompt` (vazio = `"\n"`), um `AXPopUpButton` de título `Pasta: ~/Developer/Projects/inari` (a última pasta usada), e `Ambiente: Este computador`, `Worktree` (checkbox), `Modelo: …`, `Permissões: …`.
- `AXPress` no `Pasta: …` abre um menu com `AXTextField` `Pesquisar pastas…` e `AXMenuItem`s das pastas recentes pelo nome (`inari`, `Izanagi`…); nome repetido vem com a pasta de cima: `dracamilameister ~/Developer/Projects`. Depois `Abrir uma pasta`, `Começar do zero`, `Branch`.
- A sessão existente usa a peça da F47 (`EnviaMensagem`), sem mudança.
- As sessões do app ficam em `claude-code-sessions/<conta>/<org>/local_<id>.json` com `sessionId`, `title`, `cwd`, `originCwd`, `lastActivityAt` (ms), `isArchived`.

## Restrições globais
- Textos da interface em PT-BR; identificadores em português sem acento. Horas mostradas no fuso do sistema (o do operador, São Paulo), escritas `02:00`, `amanhã 02:00`, `sex 02:00`.
- Nada exige Xcode.
- Nunca levantar, mover nem redimensionar janela do Claude; só deep link, `AXPress`, `AXValue`.
- Nunca escrever sem conferir: sessão nova só com a tela `https://claude.ai/epitaxy` única, o seletor mostrando exatamente a pasta pedida e o `Prompt` vazio.
- Arquivo da agenda: `~/Library/Application Support/Inari/agenda.json`, 0600, temporário + `rename`.
- Pedido sai da lista e é gravado **antes** do envio (nunca duas vezes).

## Foco de revisão
- Mac dormiu das 01:00 às 08:00 com pedido para 02:00 → ao acordar envia uma vez e o cartão diz o atraso (`vencidoComAtrasoDiz`, `vencidoSaiDaLista`).
- Inari fechado por mais de 12 h → não envia; cartão "não enviado" (`vencidoHaMaisDe12hViraPerdido`).
- Pasta com nome repetido no menu (dois `inari`) → não escolhe nenhum, falha "não achei" (`nomeRepetidoNaoAcha`).
- Operador digitando / rascunho no campo → tenta de novo a cada 1 min, até 5 vezes, depois desiste com cartão (`devolverTentaDeNovoAte5`).
- "Quando a cota renovar" com as duas janelas esgotadas → espera a mais tardia (`cotaDuasEsgotadasEsperaAMaisTardia`).

## Decisões assumidas
- *Assumida, a confirmar:* "quando a cota renovar" vira uma hora fixa no momento de agendar: a renovação da janela esgotada (a mais tardia, se as duas), senão a da janela de 5 h, mais 1 min. Sem renovação conhecida (sem leitura de cota), a opção fica desligada. Custo: troca de conta antes não adianta o envio.
- *Assumida, a confirmar:* pedido vencido há mais de 12 h não é enviado (cartão "não enviado"); entre 2 min e 12 h, envia com aviso de atraso. Custo: quem quer o envio de qualquer jeito reagenda.
- *Assumida, a confirmar:* sessão nova usa o que a tela do app já mostra (ambiente, worktree, modelo, permissões); o Inari só escolhe a pasta. Custo: modelo/worktree são os da última sessão criada à mão.
- *Assumida, a confirmar:* a lista de sessões do destino são as 20 mais recentes não arquivadas; as pastas, as `originCwd` delas (precisam estar no menu de recentes do app).
- *Assumida, a confirmar:* o Inari não acorda o Mac (exigiria `pmset`/root). Mac dormindo → envia ao acordar.
- *Assumida, a confirmar:* o cartão de resultado fica em "Precisa de você" até o operador clicar "Ok" (chega de madrugada, é lido de manhã).
- Achado sem conserto aqui: tela bloqueada na hora — a Acessibilidade pode não alcançar o app; vira falha com tentativa e cartão (a medir na prova se der).

### Tarefa 1: núcleo — a agenda

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/Agenda.swift`
- Mudar: `Sources/InariNucleo/Caminhos.swift` (`agenda`)
- Teste: `Tests/InariNucleoTests/AgendaTests.swift`

**Interfaces:**
- Produz:
  - `public enum DestinoDoPedido: Codable, Sendable, Equatable { case sessao(sessaoDoApp: String, titulo: String); case novaSessao(pasta: String) }` com `public var nome: String` (`titulo` / último componente da pasta, "sessão nova em inari").
  - `public enum QuandoDoPedido: Codable, Sendable, Equatable { case hora(Date); case cotaRenovar(Date) }` com `public var alvo: Date`.
  - `public struct PedidoAgendado: Codable, Sendable, Equatable, Identifiable { public var id: UUID; public var texto: String; public var destino: DestinoDoPedido; public var quando: QuandoDoPedido; public var criadoEm: Date; public var tentativas: Int; public var proximaTentativa: Date? }` (`init` com `tentativas = 0`, `proximaTentativa = nil`; decodificação tolerante a ausência dessas duas).
  - `public struct Vencimento: Sendable, Equatable { public var pedido: PedidoAgendado; public var atraso: TimeInterval; public var perdido: Bool }`.
  - `public enum RecusaDoAgendamento: Error, Equatable { case textoVazio, textoLongo, horaPassada, destinoInvalido }`.
  - `public struct Agenda: Sendable, Equatable` com constantes `atrasoTolerado = 120`, `validadeDoAtraso = 12 * 3600`, `margemDaCota = 60`, `maxTentativas = 5`, `intervaloEntreTentativas = 60`, `limiteDeTexto = 20_000`; `public private(set) var pedidos: [PedidoAgendado]` (sempre ordenados por `quando.alvo`); `init(pedidos: [PedidoAgendado] = [])`;
    - `mutating func agendar(_ p: PedidoAgendado, agora: Date) throws(RecusaDoAgendamento)` — texto aparado vazio → `.textoVazio`; > `limiteDeTexto` caracteres → `.textoLongo`; `alvo <= agora` → `.horaPassada`; `.sessao` com id fora de `local_<uuid>` (use `linkSeguroDaSessao(_:) != nil`) ou `.novaSessao` com pasta não absoluta → `.destinoInvalido`.
    - `mutating func cancelar(_ id: UUID) -> Bool`.
    - `mutating func vencidos(agora: Date) -> [Vencimento]` — tira da lista e devolve os com `alvo <= agora` e (`proximaTentativa == nil` ou `<= agora`); `atraso = agora - alvo` (sempre do alvo, mesmo em retentativa); `perdido = atraso > validadeDoAtraso`.
    - `mutating func devolver(_ p: PedidoAgendado, agora: Date) -> Bool` — `tentativas + 1`; se `>= maxTentativas` → `false` e não volta; senão `proximaTentativa = agora + intervaloEntreTentativas`, volta à lista, `true`.
    - `public static func decodificar(_ dados: Data) -> Agenda?`, `public func codificar() -> Data` (ISO 8601, `sortedKeys`; formato `{"pedidos":[…]}`).
  - `public func alvoDaCotaRenovar(cincoHoras: Janela?, semana: Janela?, agora: Date) -> Date?` — janelas com `uso >= 100` e `renovaEm > agora`: a maior `renovaEm`; nenhuma esgotada: `cincoHoras?.renovaEm` se `> agora`, senão `semana?.renovaEm` se `> agora`; senão `nil`. Soma `Agenda.margemDaCota`.
  - `public func textoDoVencimento(_ v: Vencimento, resultado: ResultadoDoEnvio?, agora: Date, fuso: TimeZone) -> String` (resultado `nil` = perdido):
    - enviou, atraso ≤ 120 s: `Pedido agendado enviado a <nome>.`
    - enviou, atraso maior: `Pedido agendado enviado a <nome>, com <duração> de atraso (o Mac dormia ou o Inari estava fechado).` — duração `25 min`, `3 h 20 min`, `5 h`.
    - perdido: `Pedido para <nome> das <hora> não foi enviado: passou da hora há mais de 12 h.` — hora `02:00` se no mesmo dia de `agora`, senão `sex 02:00`.
    - `semPermissao`: `Sem permissão de Acessibilidade: o pedido para <nome> não foi enviado.`
    - outros (desistiu): `Não consegui enviar o pedido para <nome> (<motivo>).` — motivo: `naoAchou` "não achei a tela", `rascunho` "havia rascunho no campo", `ocupado` "você estava digitando", `sessaoInvalida` "sessão inválida".
  - `Caminhos.agenda`: `pastaDeDados/agenda.json`.

- [ ] **Passo 1: testes que falham** (`AgendaTests`, datas fixas em SP como em `RetomadaPorCotaTests`):
  - `agendarOrdenaPorAlvo`; `recusaTextoVazio`, `recusaHoraPassada`, `recusaSessaoInvalida` (`"x/../y"`), `recusaPastaRelativa`.
  - `cancelarTira` (true, lista vazia; segundo cancelar false).
  - `naoVenceAntesDaHora`; `venceNaHoraESaiDaLista`; `vencidoComAtrasoDiz` (alvo 02:00, agora 08:00 → atraso 6 h, `perdido == false`, texto contém "6 h de atraso"); `vencidoHaMaisDe12hViraPerdido` (texto "não foi enviado").
  - `devolverTentaDeNovoAte5` (devolve 4× → true e espera 60 s: `vencidos(agora+30)` vazio, `vencidos(agora+60)` devolve; 5ª → false, lista vazia).
  - `cotaEsgotadaEsperaARenovacao` (5 h 100% renova 02:00 → 02:01); `cotaDuasEsgotadasEsperaAMaisTardia` (5 h 02:00, semana sex 15:00 → sex 15:01); `cotaSemEsgotarUsaACincoHoras`; `cotaSemRenovacaoEhNil`.
  - `idaEVoltaNoDisco` (codificar → decodificar igual; JSON sem `tentativas` decodifica com 0).
- [ ] **Passo 2: ver falhar** — `swift test --filter AgendaTests` → não compila (símbolos novos).
- [ ] **Passo 3: implementar** em `Agenda.swift`.
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build` → todos passam, 0 erros.
- [ ] **Passo 5: commit** — `feat: núcleo da agenda de pedidos (INA-F57)`.

### Tarefa 2: núcleo — sessões e pastas recentes, seletor de pasta, renovação da 5 h

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/SessaoNova.swift`
- Mudar: `Sources/InariNucleo/ApresentacaoDeContas.swift` (campo novo em `LinhaDeConta`, preenchido na montagem da linha)
- Teste: `Tests/InariNucleoTests/SessaoNovaTests.swift`

**Interfaces:**
- Produz:
  - `public protocol CriaSessao: Sendable { func criar(_ texto: String, naPasta pasta: String) async -> ResultadoDoEnvio }`.
  - `public let linkDeSessaoNova = URL(string: "claude://code/new?source=desktop_action")!`; `public let urlDaTelaDeSessaoNova = "https://claude.ai/epitaxy"`; `public let prefixoDoSeletorDePasta = "Pasta: "`.
  - `public func abreviarPasta(_ pasta: String, home: String) -> String` — `home` no começo vira `~` (`/Users/x/Dev/inari` → `~/Dev/inari`); pasta igual a `home` → `~`.
  - `public func tituloDoSeletorDePasta(_ pasta: String, home: String) -> String` → `"Pasta: " + abreviarPasta`.
  - `public func itemDaPasta(_ pasta: String, em titulos: [String], home: String) -> Int?` — `nome` = último componente, `pai` = `abreviarPasta(pasta sem o último componente)`. Alvo = título `"\(nome) \(pai)"`; se não houver, título exatamente `nome` **e** nenhum outro título começa com `"\(nome) "` nem é igual a `nome`. Devolve o índice só com exatamente um alvo.
  - `public struct SessaoRecente: Sendable, Equatable, Identifiable { public var sessaoDoApp: String; public var titulo: String; public var pasta: String; public var ultimaAtividade: Date; public var id: String { sessaoDoApp } }`.
  - `public func sessoesRecentes(em raiz: URL, limite: Int = 20) -> [SessaoRecente]` — lê `raiz/<conta>/<org>/local_*.json` (só leitura); pula `isArchived == true`, sem `sessionId` válido (`linkSeguroDaSessao` não nil) ou sem `title`; `pasta = originCwd ?? cwd`; repetida em várias contas → a de `lastActivityAt` maior; ordena pela atividade, mais recente primeiro; corta em `limite`.
  - `public func pastasRecentes(_ sessoes: [SessaoRecente]) -> [String]` — `pasta`s únicas, na ordem.
  - `LinhaDeConta.cincoHorasRenovaEm: Date? = nil` (preenchido com `cinco?.renovaEm`).
- [ ] **Passo 1: testes que falham** (`SessaoNovaTests`; pasta temporária com JSONs escritos no teste):
  - `abreviaAHome`; `tituloDoSeletor` (`"Pasta: ~/Developer/Projects/inari"`).
  - `achaPeloNome` (títulos da medição: `["Izanagi","inari","wicomm-design","dracamilameister ~/Developer/Projects","dracamilameister ~/Developer/Projects/dracamilameister","Abrir uma pasta"]`, pasta `~/Developer/Projects/inari` → 1); `achaPeloNomeComPai` (`/home/Developer/Projects/dracamilameister` → 3); `nomeRepetidoNaoAcha` (`["inari","inari"]` → nil); `pastaForaDoMenuNaoAcha`.
  - `sessoesRecentesOrdenaEPulaArquivadas` (3 arquivos, um arquivado, um sem título → 1… monte 4 e confira ordem e corte com `limite: 2`); `sessaoEmDuasContasFicaAMaisNova`; `pastasRecentesSemRepetir`.
  - Em `ApresentacaoDeContasTests` **não** mexer (área do INA-F40): o campo novo é coberto pelo `swift build` e pela prova.
- [ ] **Passo 2: ver falhar** — `swift test --filter SessaoNovaTests` → não compila.
- [ ] **Passo 3: implementar**.
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [ ] **Passo 5: commit** — `feat: sessões e pastas recentes e seletor de pasta da sessão nova (INA-F57)`.

### Tarefa 3: app — criador de sessão e modelo da agenda

**Risco:** não (escreve no app do Claude com a permissão que o operador deu, com as mesmas conferências da F47; não toca segredo)
**Depende de:** Tarefa 1, Tarefa 2
**Arquivos:**
- Criar: `Sources/Inari/CriadorDeSessaoDoClaude.swift`, `Sources/Inari/ModeloDaAgenda.swift`

**Interfaces:**
- Consome: tudo das Tarefas 1 e 2; `EnviaMensagem`, `podeEscreverAgora`, `campoVazio`, `linkDeVolta`, `tituloDoCampoDeMensagem`, `titulosDoBotaoEnviar` (F47).
- Produz:
  - `struct CriadorDeSessaoDoClaude: CriaSessao` — mesmo esqueleto do `EnviadorDoClaude` (fora do main actor, `AXManualAccessibility`, espera o operador parar de digitar até 30 s, guarda a conversa da tela para voltar no fim). Passos: abre `linkDeSessaoNova` sem ativar → espera (até 8 s) exatamente uma `AXWebArea` com `AXURL == urlDaTelaDeSessaoNova` e, dentro dela, exatamente um `AXPopUpButton` com título começando por `prefixoDoSeletorDePasta` e um `AXTextArea` `Prompt` → se o título do seletor ≠ `tituloDoSeletorDePasta(pasta, home: NSHomeDirectory())`: `AXPress` nele, espera (até 3 s) os `AXMenuItem` das janelas do app, `itemDaPasta` nos títulos deles → `AXPress` no item; sem item → fecha o menu (`kAXCancelAction` no seletor e tecla Escape só para o pid do Claude) e `.naoAchou`; espera (até 2 s) o título do seletor virar o esperado, senão `.naoAchou` → `Prompt` vazio, senão `.rascunho` → `AXValue` → `AXPress` em `Enviar` acima do campo → espera o campo esvaziar ou a URL da tela deixar de ser `urlDaTelaDeSessaoNova` → `.enviou`. Falha depois de escrever: limpa o campo se ainda for o nosso texto.
  - `@MainActor @Observable final class ModeloDaAgenda`:
    - `private(set) var pedidos: [PedidoAgendado]`, `private(set) var avisos: [AvisoDaAgenda]` (`struct AvisoDaAgenda: Identifiable, Equatable { let id = UUID(); let texto: String; let enviado: Bool }`), `private(set) var mudouEm: Date`, `@ObservationIgnored var renovacaoDaCota: Date?` (o app atualiza), `@ObservationIgnored var aoAvisar: (() -> Void)?` (abre a ilha).
    - `init(enviador: any EnviaMensagem, criador: any CriaSessao, arquivo: URL)`; `iniciar()` lê o disco e liga um relógio de 5 s **e** `NSWorkspace.didWakeNotification` → `passo(agora:)`; `parar()`.
    - `func agendar(texto: String, destino: DestinoDoPedido, quando: QuandoDoPedido) -> RecusaDoAgendamento?` (grava; `nil` = ok); `func cancelar(_ id: UUID)`; `func dispensar(_ aviso: AvisoDaAgenda.ID)`.
    - `passo`: não reentra enquanto envia; `vencidos` → grava → para cada um, em série: perdido → aviso; senão envia (`.sessao` → `enviador.enviar`, `.novaSessao` → `criador.criar`); `.ocupado`/`.rascunho`/`.naoAchou` → `devolver` (se `false`, aviso de desistência); `.enviou`/`.semPermissao`/`.sessaoInvalida` → aviso. Texto pelo `textoDoVencimento(…, fuso: .current)`. Aviso novo → `aoAvisar`.
    - Disco: `Agenda.codificar` em temporário 0600 + `rename` (como `ModeloDeRetomada.gravar`); erro de gravação ignorado.
- [ ] **Passo 1: implementar** os dois arquivos (comportamento já testado no núcleo; aqui é cola de AX e relógio).
- [ ] **Passo 2: ver compilar** — `swift build` → 0 erros; `swift test --filter "AgendaTests|SessaoNovaTests"` segue verde.
- [ ] **Passo 3: commit** — `feat: envio agendado e criação de sessão nova pela Acessibilidade (INA-F57)`.

### Tarefa 4: app — aba "Agendados" e cartão de resultado

**Risco:** não
**Depende de:** Tarefa 3
**Arquivos:**
- Criar: `Sources/Inari/Telas/AgendaView.swift`, `Sources/Inari/Telas/CartaoDaAgendaView.swift`
- Mudar: `Sources/Inari/Ilha/EstadoDaIlha.swift` (`Aba.agenda`), `Sources/Inari/Ilha/IlhaView.swift` (ícone `calendar.badge.clock` "Agendados" entre Contas e o espaço; `textoDoEstado`: `"nenhum agendado"`/`"1 agendado"`/`"N agendados"`; `blocos` → `AgendaView`; avisos da agenda no topo de "Precisa de você", depois da retomada), `Sources/Inari/ModeloDoApp.swift` (`let agenda = ModeloDaAgenda(enviador: EnviadorDoClaude(), criador: CriadorDeSessaoDoClaude(), arquivo: Caminhos.agenda)`; `iniciar`/`parar`; `agenda.aoAvisar = { pedirParaAbrir() }`; em `contas.aoAtualizar`, `agenda.renovacaoDaCota = alvoDaCotaRenovar(...)` da linha ativa do Claude; `avisosNaTela += agenda.avisos.count`; `agenda.mudouEm` no `max` da trava de clique)

**Interfaces:**
- Consome: `ModeloDaAgenda` (Tarefa 3), `sessoesRecentes`, `pastasRecentes`, `alvoDaCotaRenovar`.
- `AgendaView(modelo: ModeloDaAgenda, renovacaoDaCota: Date?, modo: ModoDaIlha, aoPedirTeclado: () -> Void)`:
  - Formulário: `TextField("O que pedir", text:, axis: .vertical)` (3…6 linhas; ao focar chama `aoPedirTeclado`, como em `PerguntasView`); `Picker "Para"` em `Menu`: seção "Sessões" (as `sessoesRecentes(em: claude-code-sessions)` lidas ao aparecer a aba, título) e seção "Sessão nova em" (as `pastasRecentes`, nome da pasta); `Picker "Quando"` segmentado: "Hora" | "Quando a cota renovar" (desligado sem `renovacaoDaCota`; o rótulo mostra a hora, `Quando a cota renovar (02:01)`); com "Hora", `DatePicker` só hora e minuto — data = próxima ocorrência dessa hora (hoje se ainda não passou, senão amanhã), mostrada ao lado ("hoje"/"amanhã"); botão `Agendar` (desligado sem texto); recusa aparece em texto pequeno embaixo ("Escreva o pedido", "Essa hora já passou", "Destino inválido", "Pedido longo demais").
  - Lista "Agendados": por pedido, a hora (`hoje 02:00`/`amanhã 02:00`/`sex 02:00` ou `quando a cota renovar · 02:01`), o destino (`nome`), a 1ª linha do texto, e `Cancelar` (com `aceitaClique` e `mudouEm`). Vazia: "Nada agendado."
- `CartaoDaAgendaView(aviso:, modo:, mudouEm:, aoDispensar:)`: título "Pedido agendado enviado" (ou "Pedido agendado não enviado"), o texto, botão `Ok`; compacto: linha de 38 pt como `CartaoDeRetomadaView`.

- [ ] **Passo 1: implementar**.
- [ ] **Passo 2: ver compilar** — `swift build` → 0 erros; `swift test --filter "AgendaTests|SessaoNovaTests"` verde.
- [ ] **Passo 3: commit** — `feat: aba Agendados na ilha e cartão do pedido enviado (INA-F57)`.

### Tarefa 5: docs

**Risco:** não
**Depende de:** Tarefa 4
**Arquivos:**
- Mudar: `docs/contratos.md` (seção "Agendar pedido (INA-F57)": arquivo, formato, regras de vencimento, tela de sessão nova medida), `README.md` (linha da aba Agendados, se o README lista as abas)
- Criar: `docs/adr/2026-12-04-agendar-pedido-e-sessao-nova.md` (sessão nova pela tela do app, hora fixa na cota, 12 h de validade, sem acordar o Mac)
- [ ] **Passo 1: escrever**. **Passo 2: commit** — `docs: agenda de pedidos e sessão nova pela Acessibilidade (INA-F57)`.

## Ondas
Onda 1: Tarefas 1, 2 · Onda 2: Tarefa 3 · Onda 3: Tarefa 4 · Onda 4: Tarefa 5
