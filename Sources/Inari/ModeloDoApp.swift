import AppKit
import Foundation
import InariNucleo
import Observation

@MainActor @Observable
final class ModeloDoApp {
    var pendencias: [Pendencia] = [] {
        didSet {
            atualizarHumor()
            avisarHumorDosNovos(depoisDe: oldValue)
            apertaNoClaude = ApertadorDoClaude.temPermissao
            let ids = Set(pendencias.map(\.id))
            if falhasDoEnvio.keys.contains(where: { !ids.contains($0) }) {
                falhasDoEnvio = falhasDoEnvio.filter { ids.contains($0.key) }
            }
            if chegada.chegou(pendencias.map(\.id)) {
                pedirPermissaoDeAcessibilidadeSePrecisar()
                let anteriores = Set(oldValue.map(\.id))
                pedirParaAbrir(perguntas: pendencias.filter { !anteriores.contains($0.id) && Self.decidem.contains($0.tipo) }.count)
                tocarAviso()
                anunciarChegada(depoisDe: oldValue)
            }
        }
    }
    /// O que a ilha desenha: pendências mais os cartões recém-decididos, e a trava de clique.
    private(set) var caixa = Caixa()
    /// Ajustes do operador; cada mudança é gravada em `UserDefaults`.
    var ajustes: AjustesDoInari = ModeloDoApp.carregarAjustes() {
        didSet {
            Self.gravar(ajustes)
            if ajustes.atalho != oldValue.atalho { aoMudarAtalho(ajustes.atalho) }
            if ajustes.raposinhaSolta != oldValue.raposinhaSolta { aoMudarRaposinhaSolta(ajustes.raposinhaSolta) }
            repassarLimiteDaSugestao()
            github.ligado = ajustes.github
            orca.ligado = ajustes.orca
            sessoes.comAppClaude = ajustes.sessoesDoAppClaude
            if ajustes.musica != oldValue.musica { musica.ligar(ajustes.musica) }
            reunioes.ignorados = Set(ajustes.calendariosIgnorados)
            if ajustes.reunioes != oldValue.reunioes { ligarReunioes() }
        }
    }
    /// O app tem a permissão de Acessibilidade: o cartão de sessão sugerida ganha os botões do app (INA-F19).
    /// Relido ao abrir a ilha e a cada lista nova de pendências.
    private(set) var apertaNoClaude = ApertadorDoClaude.temPermissao
    /// Encomendas (INA-F20) com aperto já lançado.
    @ObservationIgnored private var apertando: Set<UUID> = []
    /// Lembretes na tela, na ordem do vencimento.
    var lembretes: [TipoDeLembrete] = [] {
        didSet {
            guard lembretes != oldValue else { return }
            lembretesMudaramEm = Date()
            humor.lembretesMudaram(para: lembretes)
        }
    }
    /// Última mudança da lista de lembretes: entra na trava de clique dos cartões.
    private(set) var lembretesMudaramEm = Date.distantPast
    /// Sobe 1 a cada aviso novo, lembrete novo ou aviso de cota; a janela da ilha observa.
    private(set) var pedidosDeAbrir = 0
    /// Por que a ilha está discreta (modo reunião, INA-F49); `nil` fora dela. Na saída, abre uma vez e sem som.
    private(set) var reuniao: MotivoDaReuniao? {
        didSet {
            if oldValue == nil, reuniao != nil { humor.reuniaoComecou(em: Date()) }
            guard oldValue != nil, reuniao == nil, avisosNaTela > 0 else { return }
            pedirParaAbrir(aba: fimDoFoco == nil ? nil : .precisaDeVoce)
        }
    }
    /// Minutos que faltam do Foco, para a pílula e o botão; `nil` sem Foco (mesmo com reunião na frente dele).
    private(set) var minutosDoFoco: Int?
    /// O que chegou no Foco em curso; `nil` fora dele.
    @ObservationIgnored private var contagemDoFoco: ResumoDoFoco?
    /// Cartão "Foco encerrado" no topo de "Precisa de você", até o operador dispensar.
    private(set) var fimDoFoco: ResumoDoFoco?
    /// Sobe 1 a cada pulso do ponto da pílula por pedido esperando há tempo demais na reunião.
    private(set) var pulsosDaReuniao = 0
    @ObservationIgnored private var detector = DetectorDeReuniao()
    @ObservationIgnored private var ultimosSinais = SinaisDeReuniao()
    @ObservationIgnored private var ultimoPulso = Date.distantPast
    @ObservationIgnored private var leituraDaReuniao: Task<Void, Never>?
    static let passoDaReuniao: Duration = .seconds(2)
    static let passoDoPulso: TimeInterval = 30
    /// `.contas` quando o pedido é de cota; `nil` nos outros.
    private(set) var abaPedida: Aba?
    /// A janela de configurações liga aqui (Tarefa 10).
    @ObservationIgnored var abrirConfiguracoes: () -> Void = {}
    /// Abre o guia de primeira abertura (INA-F95); o `AppDelegate` liga.
    @ObservationIgnored var abrirGuia: () -> Void = {}
    /// O `AppDelegate` regrava o atalho global quando o operador escolhe outro.
    @ObservationIgnored var aoMudarAtalho: (AtalhoDaIlha) -> Void = { _ in }
    /// Liga ou desliga a janela da raposinha solta (INA-F80).
    @ObservationIgnored var aoMudarRaposinhaSolta: (Bool) -> Void = { _ in }
    var humor = HumorDaRaposinha()
    /// Roupas guardadas na Lojinha (INA-F79), gravadas em `lojinha.json`.
    private(set) var armario = Armario()
    /// Último look gravado em `raposinha.json`; `@Observable` não aceita `didSet`, então compara-se à mão.
    @ObservationIgnored private var lookGravado: LookDoDia?
    /// Preenchido quando o servidor do socket não sobe.
    var erroDeCanal: String?
    /// Cartões da caixa por arquivo na tela, mais os recém-respondidos que ficam `Caixa.permanencia` no lugar.
    private(set) var cartoesDaCaixa: [CartaoDaCaixa] = []
    /// Id → rótulo ("Respondido", "Ciente") dos cartões da caixa já respondidos.
    private(set) var respondidosDaCaixa: [String: String] = [:]
    /// Última mudança dos cartões da caixa: entra na trava de clique.
    private(set) var caixaDeArquivosMudouEm = Date.distantPast
    /// Falha ao gravar uma resposta da caixa.
    var erroDaCaixa: String?
    /// Sobe 1 quando um cartão pede o teclado (campo de texto); a janela da ilha vira janela-chave.
    private(set) var pedidosDeTeclado = 0
    let contas = ModeloDeContas()
    /// Perguntas do kit `orquestracao` (INA-F36): aba Perguntas e o aviso na pílula.
    let perguntas = ModeloDePerguntas()
    /// Aba Sessões: itens e sessões do app (INA-F60).
    let sessoes = ModeloDeSessoes()
    /// Notificação do sistema a cada entrega, parada ou pergunta das donas (INA-F91).
    @ObservationIgnored private let notificador = NotificadorDoSistema()
    /// Aba Uso e CPU/memória na pílula (INA-F73); lê os títulos das sessões para nomear os grupos.
    @ObservationIgnored lazy var uso = ModeloDeUso(titulos: sessoes.titulos)
    let github = ModeloDoGitHub()
    /// Perguntas das sessões do Orca, sem hook: entram como cartões da caixa.
    let orca = ModeloDoOrca()
    /// Retomar as sessões paradas por cota quando ela volta (INA-F47).
    let retomada = ModeloDeRetomada(enviador: ModeloDoApp.enviador, arquivo: Caminhos.paradasPorCota, ligado: { false })
    /// Um envio por vez ao app do Claude: a retomada (INA-F47) e a resposta pela ilha (INA-F56) dividem a fila.
    private static let enviador = EnvioEmSerie(EnviadorDoClaude())
    /// Resposta pela ilha que falhou, por cartão (INA-F56): o motivo fica no cartão até ele sair ou um novo envio.
    private(set) var falhasDoEnvio: [UUID: String] = [:]
    /// A música tocando (INA-F53): leitor do sistema e reserva por notificações.
    let musica = ModeloDaMusica()

    /// Reuniões do Calendário do Mac: cartões antes e o modo reunião durante o evento.
    let reunioes = ModeloDasReunioes()

    /// Dia (São Paulo) do cartão "Bom dia" na tela; `nil` sem cartão. Sai com Dispensar ou quando vira o dia.
    private(set) var diaDoResumoNaTela: String?
    /// Última vez que o "Bom dia" entrou ou saiu: entra na trava de clique.
    private(set) var resumoMudouEm = Date.distantPast
    /// As reuniões lidas quando o resumo entrou (`nil` com Reuniões desligado): evita ler o Calendário a cada desenho.
    @ObservationIgnored private var reunioesDoResumo: [EventoDoCalendario]?
    @ObservationIgnored private var despertouParaOResumo: NSObjectProtocol?
    private static let chaveDoResumo = "inari.resumo.dia"

    /// Pedidos agendados para uma sessão (INA-F57).
    let agenda = ModeloDaAgenda(enviador: EnviadorDoClaude(), criador: CriadorDeSessaoDoClaude(), arquivo: Caminhos.agenda)

    @ObservationIgnored private let coordenador = Coordenador()
    @ObservationIgnored private var servidor: ServidorDeSocket?
    @ObservationIgnored private var espelho: Task<Void, Never>?
    @ObservationIgnored private var sinais: Task<Void, Never>?
    /// Acorda o humor de tempos em tempos: é assim que a raposinha pega no sono (10 min parada).
    @ObservationIgnored private var relogioDoSono: Task<Void, Never>?
    private static let passoDoSono: TimeInterval = 15
    @ObservationIgnored private var chegada = ChegadaDeAvisos()
    @ObservationIgnored private var relogio: RelogioDeLembretes?
    @ObservationIgnored private var avisoDeCotaVisto: String?
    @ObservationIgnored private var sugestaoVista: SugestaoDeTroca?
    @ObservationIgnored private var precisaPermitirVisto = false
    @ObservationIgnored private let caixaDeArquivos = CaixaDeCartoes(raiz: Caminhos.caixa)
    @ObservationIgnored private var vigiaDaCaixa: VigiaDePasta?
    @ObservationIgnored private var releituraDaCaixa: Task<Void, Never>?
    @ObservationIgnored private var cartoesConhecidos: Set<String> = []
    /// Quanto tempo entre releituras da caixa sem evento de pasta (só para o `expiraEm` vencer sozinho).
    private static let releituraDaCaixaSemEvento: Duration = .seconds(60)

    private static let chaveDosAjustes = "inari.ajustes"

    private static func carregarAjustes() -> AjustesDoInari {
        guard let dados = UserDefaults.standard.data(forKey: chaveDosAjustes),
            let ajustes = try? JSONDecoder().decode(AjustesDoInari.self, from: dados)
        else { return AjustesDoInari() }
        return ajustes
    }

    private static func gravar(_ ajustes: AjustesDoInari) {
        guard let dados = try? JSONEncoder().encode(ajustes) else { return }
        UserDefaults.standard.set(dados, forKey: chaveDosAjustes)
    }

    /// Quantos avisos a pílula conta: pendências mais lembretes.
    /// Quando algo sob o cursor mudou pela última vez (pendências ou lembretes), para a trava de 500 ms.
    var ultimaMudancaNaLista: Date? {
        max(caixa.ultimaMudanca ?? .distantPast, lembretesMudaramEm, sugestaoMudouEm, caixaDeArquivosMudouEm, github.mudouEm, perguntas.mudouEm, retomada.mudouEm, agenda.mudouEm, reunioes.mudouEm, resumoMudouEm)
    }
    /// Última vez que o cartão da troca sugerida entrou ou saiu: entra na trava de clique.
    private(set) var sugestaoMudouEm = Date.distantPast

    var avisosNaTela: Int {
        pendencias.count + lembretes.count + (contas.sugestao == nil ? 0 : 1) + cartoesDaCaixaAbertos
            + github.avisos.count + (temCartaoDeRetomada ? 1 : 0) + agenda.avisos.count + reunioes.avisos.count
            + agenda.lembretes.filter(\.naTela).count
            + (fimDoFoco == nil ? 0 : 1)
            + (resumoNaTela ? 1 : 0)
    }

    private var resumoNaTela: Bool { diaDoResumoNaTela.map { $0 == diaDoResumo(Date()) } ?? false }

    /// O "Bom dia" montado agora sobre o que os modelos já leram (os blocos se enchem conforme as leituras chegam).
    var resumoDaManha: ResumoDaManha? {
        guard resumoNaTela else { return nil }
        return montarResumoDaManha(
            agora: Date(), reunioes: reunioesDoResumo, github: ajustes.github ? github.avisos : nil,
            agentesDoOrca: ajustes.orca ? orca.agentes : nil, perguntasDoOrca: orca.cartoes.count,
            entregues: sessoes.disponivel ? sessoes.painel.entregues : nil,
            conta: contas.linhas.first { $0.ativa && $0.produto == .claude })
    }

    /// Primeira abertura do dia depois da hora mínima: põe o "Bom dia" na tela e grava o dia.
    private func mostrarResumoSeForODia() {
        let agora = Date()
        guard deveMostrarResumo(
            agora: agora, ultimoDia: UserDefaults.standard.string(forKey: Self.chaveDoResumo),
            horaMinima: ajustes.horaDoResumo, ligado: ajustes.resumoDaManha)
        else { return }
        let dia = diaDoResumo(agora)
        UserDefaults.standard.set(dia, forKey: Self.chaveDoResumo)
        reunioesDoResumo = ajustes.reunioes ? reunioes.eventos(do: agora) : nil
        diaDoResumoNaTela = dia
        resumoMudouEm = agora
    }

    func dispensarResumo() {
        diaDoResumoNaTela = nil
        reunioesDoResumo = nil
        resumoMudouEm = Date()
    }

    /// Há contagem ou resultado de retomada na tela.
    var temCartaoDeRetomada: Bool { retomada.contagem != nil || retomada.resultado != nil }

    /// Cartões da caixa ainda sem resposta.
    private var cartoesDaCaixaAbertos: Int { cartoesDaCaixa.filter { respondidosDaCaixa[$0.id] == nil }.count }

    /// Nada na lista de cartões (hook e caixa por arquivo), nem os recém-decididos.
    var semCartoes: Bool { caixa.itens.isEmpty && cartoesDaCaixa.isEmpty }

    /// CPU e memória na pílula fechada (INA-F73); `nil` com o ajuste desligado ou sem leitura ainda.
    var cargaNaBarra: CargaDoSistema? { ajustes.usoNaBarra ? uso.carga : nil }
    /// A cota da conta em uso, na pílula; `nil` com o ajuste desligado ou sem conta nenhuma.
    var cotaNaBarra: CotaDaBarra? { ajustes.mostrarCota ? cotaDaBarra(contas.linhas, agora: contas.montadasEm) : nil }

    /// Largura do notch da tela da ilha (0 sem notch); a janela atualiza ao trocar de tela.
    var larguraDoNotch: CGFloat = 0

    /// O que a pílula recolhida diz: o cartão em que o Enter age (`cartaoDoTopo`).
    var tituloDaPilula: String? {
        if reuniao == .foco, let m = minutosDoFoco { return tr("foco \(m) min", "focus \(m) min") }
        if reuniao != nil { return nil }
        // O aviso "N perguntas pendentes" (5 s) vence o título normal.
        if let aviso = perguntas.textoDoAviso { return aviso }
        return InariNucleo.tituloDaPilula(
            temSugestao: contas.sugestao != nil, lembretes: lembretes, caixa: cartoesDaCaixa,
            respondidos: Set(respondidosDaCaixa.keys), itens: caixa.itens, github: github.avisos,
            tituloDaSessao: { TitulosDeSessao.compartilhado.titulo(de: $0) })
    }

    /// O número do selo de perguntas da pílula fechada (INA-F42); `nil` esconde.
    var seloDePerguntas: Int? {
        InariNucleo.seloDePerguntas(
            abertas: perguntas.abertas, disponivel: perguntas.disponivel, avisoNaTela: perguntas.aviso != nil)
    }

    /// O título que a pílula fechada mostra de fato: só com aviso na tela ou o aviso de perguntas.
    var tituloVisivelNaPilula: String? {
        avisosNaTela > 0 || perguntas.textoDoAviso != nil || reuniao == .foco ? tituloDaPilula : nil
    }

    /// A música na pílula fechada; `nil` sem música tocando. Com título de aviso ou modo reunião, só as barrinhas.
    var musicaNaPilula: MusicaNaPilula? {
        let situacao = musica.situacao
        guard situacao.tocando, let faixa = situacao.faixa else { return nil }
        let texto = faixa.artista.isEmpty ? faixa.titulo : "\(faixa.titulo) - \(faixa.artista)"
        return MusicaNaPilula(
            texto: texto, capa: musica.capa, soBarrinhas: reuniao != nil)
    }

    var larguraDaPilula: CGFloat {
        let daMusica = musicaNaPilula
        let letreiro = daMusica.map { !$0.soBarrinhas } ?? false
        return larguraFechada(
            comAviso: avisosNaTela > 0, comCota: cotaNaBarra != nil, comSelo: seloDePerguntas != nil,
            comMusica: daMusica != nil, comUso: cargaNaBarra != nil,
            direitaDaMusica: letreiro ? MedidasDoLetreiro.naFaixa : MedidasDoLetreiro.barrinhasNaFaixa,
            caracteresDoTitulo: tituloVisivelNaPilula?.count ?? 0, notch: larguraDoNotch)
    }

    /// `perguntas` > 0: a chegada traz pergunta ou permissão, que passa pelo Foco (não pela reunião).
    func pedirParaAbrir(aba: Aba? = nil, perguntas: Int = 0) {
        if contagemDoFoco != nil {
            if perguntas > 0 { contagemDoFoco?.perguntas += perguntas } else { contagemDoFoco?.avisos += 1 }
        }
        guard reuniao == nil || (reuniao == .foco && perguntas > 0) else { return }
        abaPedida = aba
        pedidosDeAbrir += 1
    }

    /// Tipos de pendência que pedem decisão do operador.
    private static let decidem: [Pendencia.Tipo] = [.permissao, .pergunta, .pedidoNoApp]

    /// Botão do Foco: liga pela duração dos ajustes ou encerra o que está correndo.
    func alternarFoco() {
        let agora = Date()
        if detector.focoAte == nil {
            detector.ligarFoco(minutos: ajustes.duracaoDoFoco, em: agora)
            contagemDoFoco = ResumoDoFoco()
            fimDoFoco = nil
        } else {
            _ = detector.encerrarFoco(antes: true, em: agora)
            terminarFoco(em: agora)
        }
        reavaliarReuniao(em: agora)
    }

    func dispensarFimDoFoco() { fimDoFoco = nil }

    private func terminarFoco(em agora: Date) {
        fimDoFoco = contagemDoFoco ?? ResumoDoFoco()
        contagemDoFoco = nil
        humor.focoAcabou(em: agora)
    }

    /// Toque no botão da ilha: com o manual vigente desliga; senão liga por 1 h. Reavalia na hora.
    func alternarReuniaoManual() {
        let agora = Date()
        if detector.manualAte.map({ agora < $0 }) ?? false {
            detector.desligarManual()
        } else {
            detector.ligarManual(em: agora)
        }
        reavaliarReuniao(em: agora)
    }

    private func reavaliarReuniao(em agora: Date) {
        if detector.encerrarFoco(em: agora) { terminarFoco(em: agora) }
        let minutos = detector.focoAte.map { Int(($0.timeIntervalSince(agora) / 60).rounded(.up)) }
        if minutos != minutosDoFoco { minutosDoFoco = minutos }
        let nova = detector.avaliar(ultimosSinais, automatico: ajustes.reuniaoAutomatica && LeitorDeReuniao.disponivel, em: agora)
        if nova != reuniao { reuniao = nova }
    }

    /// Guarda os sinais lidos, reavalia o modo e, dentro dele, pulsa o ponto se um pedido espera há tempo.
    private func aplicarSinaisDaReuniao(_ sinais: SinaisDeReuniao) {
        let agora = Date()
        ultimosSinais = sinais
        reavaliarReuniao(em: agora)
        guard reuniao != nil, agora.timeIntervalSince(ultimoPulso) >= Self.passoDoPulso else { return }
        let criadas = pendencias.filter { $0.tipo == .permissao || $0.tipo == .pergunta }.map(\.criadaEm)
        if pedeAtencao(pedidosCriadosEm: criadas, em: agora) {
            pulsosDaReuniao += 1
            ultimoPulso = agora
        }
    }

    /// Quando o VoiceOver falou pela última vez (INA-F89); evita rajada de anúncios.
    @ObservationIgnored private var ultimoAnuncio: Date?

    /// Avisa o VoiceOver de pedido novo (permissão, pergunta, pedido no app): só o tipo, nunca o conteúdo.
    private func anunciarChegada(depoisDe antes: [Pendencia]) {
        let anteriores = Set(antes.map(\.id))
        let decidem = Self.decidem
        let novos = pendencias.filter { !anteriores.contains($0.id) }.map(\.tipo)
        let esperando = pendencias.filter { decidem.contains($0.tipo) }.count
        let agora = Date()
        guard let texto = anuncioDeChegada(
            novos: novos, esperando: esperando, emReuniao: reuniao != nil, ultimoAnuncio: ultimoAnuncio, agora: agora)
        else { return }
        ultimoAnuncio = agora
        NSAccessibility.post(
            element: NSApp as Any, notification: .announcementRequested,
            userInfo: [.announcement: texto, .priority: NSAccessibilityPriorityLevel.high.rawValue])
    }

    /// O som de aviso; calado com o som desligado ou no modo reunião.
    private func tocarAviso() {
        if ajustes.som && reuniao == nil { NSSound(named: "Tink")?.play() }
    }

    // MARK: - Teclado (INA-F6)

    /// O primeiro cartão ainda sem desfecho, na ordem em que a ilha desenha.
    var cartaoDoTopo: CartaoDoTopo? {
        InariNucleo.cartaoDoTopo(
            temSugestao: contas.sugestao != nil, lembretes: lembretes, caixa: cartoesDaCaixa,
            respondidos: Set(respondidosDaCaixa.keys), itens: caixa.itens, github: github.avisos)
    }

    /// Enter/Esc no cartão do topo, com a mesma trava de 500 ms dos cliques. `false` quando nada foi feito.
    @discardableResult
    func executar(_ gesto: GestoDoTeclado) -> Bool {
        let mudouEm = ultimaMudancaNaLista
        guard aceitaClique(agora: Date(), ultimaMudanca: mudouEm) else { return false }
        switch gesto {
        case .trocar: contas.aceitarSugestao()
        case .dispensarTroca: contas.dispensarSugestao()
        case .confirmarLembrete(let tipo): confirmarLembrete(tipo)
        case .adiarLembrete(let tipo): adiarLembrete(tipo)
        case .aceitarRecomendacao(let id): return aceitarRecomendacao(id, mudouEm: mudouEm)
        case .agir(let acao, let id):
            guard let item = caixa.itens.first(where: { $0.id == id }) else { return false }
            return agir(acao, em: item.pendencia, mudouEm: mudouEm)
        case .abrirGitHub(let id):
            guard let aviso = github.avisos.first(where: { $0.id == id }) else { return false }
            github.abrir(aviso)
        case .dispensarGitHub(let id):
            guard let aviso = github.avisos.first(where: { $0.id == id }) else { return false }
            github.dispensar(aviso)
        case .fecharIlha, .nada, .repassar: return false
        }
        return true
    }

    func confirmarLembrete(_ tipo: TipoDeLembrete) {
        relogio?.confirmar(tipo)
        lembretes.removeAll { $0 == tipo }
        humor.lembreteConfirmado()
    }

    func adiarLembrete(_ tipo: TipoDeLembrete) {
        relogio?.adiar(tipo)
        lembretes.removeAll { $0 == tipo }
    }

    /// Liga ou desliga as reuniões do calendário conforme o ajuste (ligar pede o acesso na primeira vez).
    func ligarReunioes() {
        let ligado = ajustes.reunioes
        Task { await reunioes.ligar(ligado) }
    }

    private func repassarLimiteDaSugestao() {
        contas.limiteDaSugestao = ajustes.sugerirTroca ? Double(ajustes.limiteDeTroca) : nil
    }

    /// Reage a cada aviso de cota ou sugestão de troca nova e se rearma. Os dois juntos: abre em "Precisa de você",
    /// onde está o cartão da sugestão.
    private func observarAvisoDeCota() {
        let (aviso, sugestao, precisaPermitir) = withObservationTracking {
            (contas.aviso, contas.sugestao, contas.precisaPermitir)
        } onChange: { [weak self] in
            Task { @MainActor in self?.observarAvisoDeCota() }
        }
        let avisoNovo = aviso != avisoDeCotaVisto && aviso != nil
        let sugestaoNova = sugestao != sugestaoVista && sugestao != nil
        let permissaoNova = precisaPermitir && !precisaPermitirVisto
        precisaPermitirVisto = precisaPermitir
        avisoDeCotaVisto = aviso
        if sugestao != sugestaoVista { sugestaoMudouEm = Date() }
        sugestaoVista = sugestao
        if sugestaoNova {
            pedirParaAbrir()
        } else if avisoNovo || permissaoNova {
            pedirParaAbrir(aba: .contas)
        }
    }

    func iniciar() {
        ligarReacoesAosEventos()
        retomada.ligado = { [weak self] in self?.ajustes.retomarPorCota ?? false }
        retomada.aoAbrirContagem = { [weak self] in self?.pedirParaAbrir() }
        agenda.aoAvisar = { [weak self] in self?.pedirParaAbrir() }
        agenda.aoLembrar = { [weak self] lembrados in
            guard let self else { return }
            self.pedirParaAbrir()
            self.tocarAviso()
            // A ilha não vai abrir sozinha (reunião ou "abrir sozinha" desligado): o macOS avisa, se já permitido.
            if self.reuniao != nil || !self.ajustes.abrirSozinha { self.notificador.mostrar(lembretes: lembrados) }
        }
        contas.aoAtualizar = { [weak self] in
            guard let self else { return }
            self.atualizarTristeza()
            self.retomada.cotasMudaram(self.cotaDaContaAtivaDoClaude())
            self.agenda.renovacaoDaCota = self.renovacaoDaCotaDoClaude()
        }
        contas.aoTrocarDeConta = { [weak self] in
            self?.humor.contaTrocou(em: Date())
            self?.retomada.contaTrocou()
        }
        vestirLookDoDiaNoInicio()
        repassarLimiteDaSugestao()
        contas.iniciar()
        observarAvisoDeCota()
        let relogio = RelogioDeLembretes(modelo: self)
        self.relogio = relogio
        relogio.iniciar()
        retomada.iniciar()
        agenda.iniciar()
        reunioes.ignorados = Set(ajustes.calendariosIgnorados)
        reunioes.aoAvisar = { [weak self] in
            guard let self else { return }
            self.pedirParaAbrir()
            self.tocarAviso()
        }
        if ajustes.reunioes { ligarReunioes() }
        // O Mac acordou depois da hora mínima: abre a ilha, que mostra o "Bom dia" (`ilhaAbriu`).
        despertouParaOResumo = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, deveMostrarResumo(
                    agora: Date(), ultimoDia: UserDefaults.standard.string(forKey: Self.chaveDoResumo),
                    horaMinima: self.ajustes.horaDoResumo, ligado: self.ajustes.resumoDaManha)
                else { return }
                self.pedirParaAbrir(aba: .precisaDeVoce)
            }
        }
        let coordenador = coordenador
        let retomada = retomada
        let servidor = ServidorDeSocket(
            caminho: Caminhos.socket,
            aoReceber: { [weak self] envelope in
                // Sessão de dentro do Orca com o Orca ligado: ele já mostra o cartão (não duplica).
                if envelope.doOrca == true, await MainActor.run(body: { self?.ajustes.orca ?? false }) { return .semDecisao }
                await MainActor.run { retomada.receber(envelope) }
                return await coordenador.receber(envelope)
            },
            aoCair: { await coordenador.abandonar($0) })
        do {
            try servidor.iniciar()
            self.servidor = servidor
        } catch {
            erroDeCanal = tr("Não consegui abrir o canal com o Claude: \(error.localizedDescription)", "Could not open the channel with Claude: \(error.localizedDescription)")
        }
        iniciarCaixaDeArquivos()
        github.aoChegar = { [weak self] in
            guard let self else { return }
            self.pedirParaAbrir()
            self.tocarAviso()
        }
        github.iniciar(ligado: ajustes.github)
        orca.aoMudar = { [weak self] in self?.recarregarCaixa() }
        orca.iniciar(ligado: ajustes.orca)
        sessoes.comAppClaude = ajustes.sessoesDoAppClaude
        perguntas.aoMudarDisponivel = { [weak self] _ in self?.recarregarCaixa() }
        perguntas.iniciar()
        notificador.iniciar()
        notificador.aoClicar = { [weak self] destino in
            guard let self else { return }
            switch destino {
            case .perguntas: self.pedirParaAbrir(aba: .perguntas)
            case .caixa: self.pedirParaAbrir(aba: .precisaDeVoce)
            case .entregues:
                self.sessoes.mostrarEntregues()
                self.pedirParaAbrir(aba: .sessoes)
            }
        }
        if ajustes.avisarDonas { notificador.pedirPermissao() }
        sessoes.aoAvisar = { [weak self] avisos in
            guard let self else { return }
            if avisos.contains(where: \.entregou) { self.humor.donaEntregou(em: Date()) }
            guard self.ajustes.avisarDonas else { return }
            self.notificador.mostrar(avisos)
        }
        sessoes.iniciar()
        sinais = Task { [weak self] in
            for await sinal in coordenador.sinais {
                guard let self else { return }
                self.humor.sinal(sinal, em: Date())
            }
        }
        relogioDoSono = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Self.passoDoSono))
                guard let self else { return }
                let agora = Date()
                self.humor.tempoPassou(em: agora)
                self.renovarLookSeVenceu(em: agora)
            }
        }
        musica.aoMudarDanca = { [weak self] in self?.humor.musicaMudou(dancando: $0) }
        musica.ligar(ajustes.musica)
        leituraDaReuniao = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.passoDaReuniao)
                guard let automatico = self?.ajustes.reuniaoAutomatica else { return }
                // Sem a detecção automática, o modo manual só precisa dos prazos: não consulta a captura de tela.
                var sinais = automatico && LeitorDeReuniao.disponivel
                    ? await Task.detached { LeitorDeReuniao.ler() }.value : SinaisDeReuniao()
                guard let self, !Task.isCancelled else { return }
                sinais.emEvento = self.ajustes.reuniaoNoEvento && self.reunioes.emCurso != nil
                self.aplicarSinaisDaReuniao(sinais)
            }
        }
        espelho = Task { [weak self] in
            for await lista in await coordenador.observar() {
                guard let self else { return }
                self.pendencias = lista
                self.caixa.receber(lista, agora: Date())
                self.apertarEncomendas(lista)
            }
        }
    }

    /// Lê o armário e o look gravado. Sem `lojinha.json` (primeira abertura da Lojinha) começa sem nada e grava o
    /// armário vazio; ilegível, vai para `lojinha.json.bak` e o look vestido fica; com ele, veste o look guardado
    /// (mesmo vencido: a troca vem no próximo `renovarLookSeVenceu`).
    private func vestirLookDoDiaNoInicio() {
        let agora = Date()
        let guardado = GuardaRoupa.carregar(Caminhos.raposinha)
        lookGravado = guardado
        switch Armario.ler(Caminhos.lojinha) {
        case .lido(let carregado):
            armario = carregado
            humor.vestirLook(guardado ?? LookDoDia(pecas: [], ate: proximoAte(agora)))
        case .ilegivel:
            // Não é a primeira abertura: guarda o arquivo estragado em `.bak` e mantém o look vestido.
            let bak = URL(fileURLWithPath: Caminhos.lojinha.path + ".bak")
            try? FileManager.default.removeItem(at: bak)
            try? FileManager.default.moveItem(at: Caminhos.lojinha, to: bak)
            armario = Armario()
            try? armario.gravar(em: Caminhos.lojinha)
            humor.vestirLook(guardado ?? LookDoDia(pecas: [], ate: Armario.fixo))
        case .ausente:
            armario = Armario()
            try? armario.gravar(em: Caminhos.lojinha)
            humor.vestirLook(LookDoDia(pecas: [], ate: Armario.fixo))
        }
        gravarLookSeMudou()
    }

    /// Look vencido e sem outro à espera: pede a próxima roupa ao armário; sem outra, fica na atual sem vencer.
    /// Com "Reduzir movimento" veste direto; senão a troca espera a batida `vestirDoDia` de um roteiro. Grava o
    /// look que o roteiro tenha aplicado.
    private func renovarLookSeVenceu(em agora: Date) {
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion, humor.lookPendente != nil {
            humor.vestirPendente()  // sem cena para a batida `vestirDoDia`: não fica preso
        } else if let atual = humor.look, atual.vencido(em: agora), humor.lookPendente == nil {
            var gerador = SystemRandomNumberGenerator()
            if let novo = armario.lookDaVez(
                depois: atual.pecas, em: agora, fator: RaposinhaView.fatorDoRelogio, usando: &gerador)
            {
                if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                    humor.vestirLook(novo)
                } else {
                    humor.proporLook(novo)
                }
            } else {
                humor.vestirLook(LookDoDia(pecas: atual.pecas, ate: Armario.fixo))
            }
        }
        gravarLookSeMudou()
    }

    /// Escolha na Lojinha: veste já, descarta a troca que esperava e recomeça a contagem do revezamento.
    func vestirNaLojinha(_ pecas: [Acessorio]) {
        humor.descartarPendente()
        humor.vestirLook(LookDoDia(pecas: pecas, ate: proximoAte(Date())))
        gravarLookSeMudou()
    }

    /// Guarda a roupa vestida no armário (sem duplicar) e recalcula quando o revezamento troca.
    func guardarRoupa() {
        armario.guardar(Roupa(pecas: humor.look?.pecas ?? []))
        try? armario.gravar(em: Caminhos.lojinha)
        renovarAteDoLookVestido()
    }

    /// Tira a roupa do armário; a vestida continua vestida, só muda o `ate`.
    func tirarRoupa(_ r: Roupa) {
        armario.tirar(r)
        try? armario.gravar(em: Caminhos.lojinha)
        renovarAteDoLookVestido()
    }

    /// A troca que esperava pode ser de uma roupa que saiu do armário: descarta e recomeça a contagem.
    private func renovarAteDoLookVestido() {
        humor.descartarPendente()
        humor.vestirLook(LookDoDia(pecas: humor.look?.pecas ?? [], ate: proximoAte(Date())))
        gravarLookSeMudou()
    }

    /// Revezando: agora + duração sorteada (mesma regra de `lookDaVez`); senão fixo.
    private func proximoAte(_ agora: Date) -> Date {
        guard armario.reveza else { return Armario.fixo }
        var gerador = SystemRandomNumberGenerator()
        let duracao =
            Double.random(in: GuardaRoupa.duracaoMinima...GuardaRoupa.duracaoMaxima, using: &gerador)
            / max(RaposinhaView.fatorDoRelogio, 1)
        return agora.addingTimeInterval(duracao)
    }

    /// O dia que a Lojinha vê (data comemorativa): o forçado na hora de agora, senão hoje.
    var diaDaLojinha: Date {
        let agora = Date()
        return Self.diaForcado.flatMap { Self.mesmaHora(de: agora, no: $0, calendario: .current) } ?? agora
    }

    private static let variavelDaData = "INARI_DATA_DA_RAPOSINHA"

    /// Dia que a Lojinha vê no lugar de hoje, para a prova (`AAAA-MM-DD`, INA-F44); nil sem a variável.
    private static let diaForcado: DateComponents? = {
        guard let texto = ProcessInfo.processInfo.environment[variavelDaData] else { return nil }
        let partes = texto.split(separator: "-").compactMap { Int($0) }
        guard partes.count == 3 else { return nil }
        return DateComponents(year: partes[0], month: partes[1], day: partes[2])
    }()

    private static func mesmaHora(de agora: Date, no dia: DateComponents, calendario: Calendar) -> Date? {
        var partes = calendario.dateComponents([.hour, .minute, .second], from: agora)
        partes.year = dia.year
        partes.month = dia.month
        partes.day = dia.day
        return calendario.date(from: partes)
    }

    /// Erro de gravação é ignorado: o look do dia é só um enfeite.
    private func gravarLookSeMudou() {
        guard let look = humor.look, look != lookGravado else { return }
        // Só marca como gravado se deu certo; senão tenta de novo no próximo relógio.
        guard (try? GuardaRoupa.gravar(look, em: Caminhos.raposinha)) != nil else { return }
        lookGravado = look
    }

    func parar() {
        gravarLookSeMudou()
        if let despertouParaOResumo { NSWorkspace.shared.notificationCenter.removeObserver(despertouParaOResumo) }
        github.parar()
        orca.parar()
        retomada.parar()
        agenda.parar()
        perguntas.parar()
        sessoes.parar()
        uso.parar()
        vigiaDaCaixa?.parar()
        releituraDaCaixa?.cancel()
        contas.parar()
        relogio?.parar()
        espelho?.cancel()
        sinais?.cancel()
        relogioDoSono?.cancel()
        leituraDaReuniao?.cancel()
        reunioes.parar()
        musica.ligar(false)
        servidor?.parar()
    }

    /// A cota da conta em uso do Claude, para a retomada; sem conta ativa, `nil`.
    private func cotaDaContaAtivaDoClaude() -> Cota? {
        guard let l = contas.linhas.first(where: { $0.ativa && $0.produto == .claude }) else { return nil }
        return Cota(
            cincoHoras: l.usoCincoHoras.map { Janela(uso: $0) }, semana: l.usoSemana.map { Janela(uso: $0) },
            lidaEm: l.lidaEm)
    }

    /// Quando a cota da conta em uso do Claude renova (com margem), para "Quando a cota renovar"; sem leitura, `nil`.
    private func renovacaoDaCotaDoClaude() -> Date? {
        guard let l = contas.linhas.first(where: { $0.ativa && $0.produto == .claude }) else { return nil }
        return alvoDaCotaRenovar(
            cincoHoras: l.usoCincoHoras.map { Janela(uso: $0, renovaEm: l.cincoHorasRenovaEm) },
            semana: l.usoSemana.map { Janela(uso: $0, renovaEm: l.semanaRenovaEm) }, agora: Date())
    }

    /// A raposinha fica triste com a cota da conta ativa perto do fim (não com a leitura falhando, INA-F78).
    private func atualizarTristeza() {
        humor.cotaMudou(perto: contas.cotaPerto)
    }

    /// Clique num botão do cartão. `mudouEm`: última mudança do que estava sob o cursor (painel ou balão);
    /// dentro da trava o clique é ignorado e devolve `false`. Pendência que já sumiu: o coordenador ignora.
    @discardableResult
    func agir(_ acao: Acao, em p: Pendencia, escolhas: [String: [String]] = [:], mudouEm: Date?) -> Bool {
        let aceita = executar(acao, em: p, escolhas: escolhas, mudouEm: mudouEm)
        if aceita, let doOperador = acaoDoOperador(acao) { humor.operador(doOperador, em: Date()) }
        return aceita
    }

    /// Como o humor enxerga o botão; abrir no Claude não decide nada.
    private func acaoDoOperador(_ acao: Acao) -> AcaoDoOperador? {
        switch acao {
        case .permitir, .permitirSempre, .responder, .criarSessao, .fazerAqui: .aprovou
        case .negar: .negou
        case .dispensar, .descartarSugestao: .dispensou
        case .abrirNoClaude: nil
        }
    }

    private func executar(_ acao: Acao, em p: Pendencia, escolhas: [String: [String]], mudouEm: Date?) -> Bool {
        let agora = Date()
        guard aceitaClique(agora: agora, ultimaMudanca: mudouEm) else { return false }
        if p.tipo == .permissao, acao != .descartarSugestao, let botao = BotaoDoApp(acao) {
            // Um clique só (INA-F20): aprova o pedido; o aperto sai quando o `PostToolUse` trouxer a tarefa.
            // Hook já solto: o coordenador recusa e o cartão segue como está.
            let coordenador = coordenador
            let link = linkDaSessao(de: p)
            let produto = p.produto
            Task { @MainActor [weak self] in
                // Hook vencido entre o clique e a vez do coordenador: o pedido está no app, abre a sessão.
                if await !coordenador.encomendar(p.id, botao) { self?.abrirNoClaude(link, produto: produto) }
            }
            return true
        }
        if p.tipo != .permissao, let botao = BotaoDoApp(acao) {
            apertarNoApp(botao, acao: acao, em: p)
            return true
        }
        if acao == .abrirNoClaude { abrirNoClaude(linkDaSessao(de: p), produto: p.produto) }
        guard let decisao = decisao(para: acao, em: p, escolhas: escolhas) else { return true }
        if acao == .abrirNoClaude, p.expiraEm != nil {
            // O pedido segue aberto no app: solta o hook (o aviso nativo assume) e o cartão fica (INA-F15).
            let coordenador = coordenador
            Task { await coordenador.soltar(p.id) }
            return true
        }
        caixa.decidido(p.id, Desfecho(acao), agora: agora)
        agendarLimpeza()
        let coordenador = coordenador
        Task { await coordenador.decidir(p.id, decisao) }
        return true
    }

    /// Encomendas (INA-F20) cuja tarefa já chegou: aperta cada uma uma vez só.
    private func apertarEncomendas(_ lista: [Pendencia]) {
        apertando.formIntersection(lista.map(\.id))
        for p in lista where !apertando.contains(p.id) {
            guard let botao = p.encomenda, propostaDeSessao(p.evento)?.tarefa != nil else { continue }
            apertando.insert(p.id)
            let acao: Acao = switch botao {
            case .criarSessao: .criarSessao
            case .fazerAqui: .fazerAqui
            case .descartar: .descartarSugestao
            }
            apertarNoApp(botao, acao: acao, em: p)
        }
    }

    /// Abre a sessão pelo deep link e aperta o botão do cartão nativo; sem permissão ou sem achar, o desfecho é o recuo.
    private func apertarNoApp(_ botao: BotaoDoApp, acao: Acao, em p: Pendencia) {
        abrirNoClaude(linkDaSessao(de: p), produto: p.produto)
        let titulo = propostaDeSessao(p.evento)?.titulo ?? ""
        Task { @MainActor [weak self] in
            let resultado: ResultadoDoAperto = titulo.isEmpty ? .naoAchou : await ApertadorDoClaude.apertar(botao, titulo: titulo)
            guard let self else { return }
            let desfecho: Desfecho = resultado == .apertou ? Desfecho(acao) : .naoAchouNoApp
            self.caixa.decidido(p.id, desfecho, agora: Date())
            self.agendarLimpeza()
            await self.coordenador.decidir(p.id, .semDecisao)
        }
    }

    /// Primeiro cartão de iniciativa própria sem permissão: explica uma vez e leva aos Ajustes do Sistema.
    private func pedirPermissaoDeAcessibilidadeSePrecisar() {
        guard !ApertadorDoClaude.temPermissao, !ajustes.pediuAcessibilidade,
            pendencias.contains(where: { propostaDeSessao($0.evento)?.tarefa != nil })
        else { return }
        ajustes.pediuAcessibilidade = true
        let alerta = NSAlert()
        alerta.messageText = tr("Criar sessões pelo Inari", "Create sessions from Inari")
        alerta.informativeText =
            tr(
                "Para apertar Criar sessão, Fazer aqui e Descartar no app do Claude, o Inari precisa da permissão de Acessibilidade. Sem ela, o cartão só abre a sessão.",
                "To press Create session, Do it here and Discard in the Claude app, Inari needs the Accessibility permission. Without it, the card only opens the session.")
        alerta.addButton(withTitle: tr("Abrir Ajustes do Sistema", "Open System Settings"))
        alerta.addButton(withTitle: tr("Agora não", "Not now"))
        // Fora do `didSet`: o `runModal` gira o run loop e a lista pode mudar de novo enquanto o alerta está aberto.
        Task { @MainActor in
            NSApp.activate()
            if alerta.runModal() == .alertFirstButtonReturn { ApertadorDoClaude.pedirPermissao() }
        }
    }

    /// Relê a permissão de Acessibilidade (a ilha chama ao abrir).
    func relerPermissaoDeAcessibilidade() {
        apertaNoClaude = ApertadorDoClaude.temPermissao
    }

    // MARK: - Caixa por arquivo

    private func iniciarCaixaDeArquivos() {
        let vigia = VigiaDePasta(pasta: caixaDeArquivos.entrada, fila: DispatchQueue(label: "inari.caixa")) {
            [weak self] in
            Task { @MainActor in self?.recarregarCaixa() }
        }
        vigia.iniciar()
        vigiaDaCaixa = vigia
        recarregarCaixa()
        releituraDaCaixa = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.releituraDaCaixaSemEvento)
                self?.recarregarCaixa()
            }
        }
    }

    /// Relê `entrada/`. Mantém a ordem dos que já estão na tela (nada pula sob o cursor) e os recém-respondidos.
    private func recarregarCaixa() {
        let lidos = cartoesDaCaixaVisiveis(caixaDeArquivos.ler(agora: Date()), abaDePerguntas: perguntas.disponivel)
            + orca.cartoes
        let porId = Dictionary(lidos.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var nova = cartoesDaCaixa.compactMap { c in respondidosDaCaixa[c.id] != nil ? c : porId[c.id] }
        let presentes = Set(nova.map(\.id))
        nova += lidos.filter { !presentes.contains($0.id) }
        respondidosDaCaixa = respondidosDaCaixa.filter { id, _ in nova.contains { $0.id == id } }
        guard nova != cartoesDaCaixa else { return }
        cartoesDaCaixa = nova
        caixaDeArquivosMudouEm = Date()
        atualizarHumor()
        let novos = Set(lidos.map(\.id)).subtracting(cartoesConhecidos)
        // Esquece quem saiu: a mesma pergunta gravada de novo volta a abrir a ilha.
        cartoesConhecidos = Set(nova.map(\.id))
        if !novos.isEmpty {
            pedirParaAbrir(perguntas: novos.count)
            tocarAviso()
            if ajustes.avisarDonas {
                notificador.mostrar(perguntas: nova.filter { novos.contains($0.id) && $0.origem == origemDoOrca })
            }
        }
    }

    /// Grava `saida/<id>.json` com `resposta`. Dentro da trava, já respondido ou sumido: nada, devolve `false`.
    @discardableResult
    func responderCartao(_ id: String, com resposta: String, mudouEm: Date?) -> Bool {
        let agora = Date()
        guard aceitaClique(agora: agora, ultimaMudanca: mudouEm), respondidosDaCaixa[id] == nil,
            let cartao = cartoesDaCaixa.first(where: { $0.id == id })
        else { return false }
        if cartao.origem == origemDoOrca { return responderNoOrca(cartao, com: resposta, agora: agora) }
        do {
            try caixaDeArquivos.responder(cartao, com: resposta, agora: agora)
        } catch {
            erroDaCaixa = tr("Não consegui gravar a resposta de \(id): \(error.localizedDescription)", "Could not save the reply to \(id): \(error.localizedDescription)")
            return false
        }
        erroDaCaixa = nil
        respondidosDaCaixa[id] = cartao.resposta == .aviso ? tr("Ciente", "Got it") : tr("Respondido", "Answered")
        caixaDeArquivosMudouEm = agora
        atualizarHumor()
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(Caixa.permanencia))
            self?.respondidosDaCaixa[id] = nil
            self?.recarregarCaixa()
        }
        return true
    }

    /// O envio ao Orca leva ~1 s: o cartão já mostra "Enviando…" e não aceita outro clique.
    private func responderNoOrca(_ cartao: CartaoDaCaixa, com resposta: String, agora: Date) -> Bool {
        respondidosDaCaixa[cartao.id] = tr("Enviando…", "Sending…")
        caixaDeArquivosMudouEm = agora
        atualizarHumor()
        Task { [weak self] in
            guard let self else { return }
            let foi = await self.orca.responder(cartao, com: resposta)
            if foi {
                self.erroDaCaixa = nil
                self.respondidosDaCaixa[cartao.id] = cartao.resposta == .aviso ? tr("Abrindo o Orca", "Opening Orca") : tr("Respondido", "Answered")
            } else {
                self.respondidosDaCaixa[cartao.id] = nil
                self.erroDaCaixa = tr("O Orca não aceitou a resposta para \(cartao.titulo).", "Orca did not take the reply to \(cartao.titulo).")
            }
            self.caixaDeArquivosMudouEm = Date()
            self.atualizarHumor()
            guard foi else { return }
            try? await Task.sleep(for: .seconds(Caixa.permanencia))
            self.respondidosDaCaixa[cartao.id] = nil
            self.recarregarCaixa()
        }
        return true
    }

    /// Esconde o cartão do Orca sem responder.
    func dispensarCartaoDoOrca(_ id: String) {
        guard let cartao = cartoesDaCaixa.first(where: { $0.id == id }), cartao.origem == origemDoOrca else { return }
        orca.dispensar(cartao)
    }

    /// A resposta da recomendação (`respostaDaRecomendacao`). O atalho de teclado (INA-F6) chama esta.
    @discardableResult
    func aceitarRecomendacao(_ id: String, mudouEm: Date?) -> Bool {
        guard let cartao = cartoesDaCaixa.first(where: { $0.id == id }),
            let resposta = respostaDaRecomendacao(cartao)
        else { return false }
        return responderCartao(id, com: resposta, mudouEm: mudouEm)
    }

    /// A raposinha escuta enquanto houver pedido sem resposta (hook ou caixa por arquivo).
    private func atualizarHumor() {
        humor.pendenciasMudaram(para: pendencias.count + cartoesDaCaixaAbertos)
        humor.esperandoNoApp(pendencias.contains { $0.soltoNoApp })
    }

    /// Cada id que não estava na lista anterior é um aviso novo para a raposinha, na ordem da lista.
    private func avisarHumorDosNovos(depoisDe anteriores: [Pendencia]) {
        let conhecidos = Set(anteriores.map(\.id))
        let agora = Date()
        for p in pendencias where !conhecidos.contains(p.id) { humor.avisoChegou(p.tipo, em: agora) }
    }

    /// A ilha acabou de abrir: com aviso na tela a raposinha lê a notinha.
    func ilhaAbriu() {
        mostrarResumoSeForODia()
        humor.ilhaAbriu(comAvisos: avisosNaTela > 0, em: Date())
    }

    func pedirTeclado() {
        pedidosDeTeclado += 1
    }

    /// Manda `texto` à sessão do cartão "Esperando você" (INA-F56) pela peça da F47, sem trazer o Claude para a frente.
    /// O cartão fica segurado em "Enviando…" (o `UserPromptSubmit` da própria resposta o tiraria da lista antes do fim).
    /// Enviou: "Enviado" e sai. Falhou: volta aos botões com o motivo. Dentro da trava, texto vazio, cartão já
    /// decidido ou que não aceita resposta: nada, devolve `false`.
    @discardableResult
    func responderNaSessao(_ p: Pendencia, texto: String, mudouEm: Date?) -> Bool {
        let limpo = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        let agora = Date()
        guard !limpo.isEmpty, aceitaClique(agora: agora, ultimaMudanca: mudouEm),
            caixa.itens.contains(where: { $0.id == p.id && $0.desfecho == nil }),
            cartao(de: p).aceitaResposta, let sessaoDoApp = p.sessaoDoApp
        else { return false }
        falhasDoEnvio[p.id] = nil
        caixa.segurar(p.id, .enviando, agora: agora)
        Task { @MainActor [weak self] in
            let resultado = await Self.enviador.enviar(limpo, para: sessaoDoApp)
            guard let self else { return }
            let motivo = mensagemDoEnvio(resultado)
            self.caixa.soltar(p.id, motivo == nil ? .enviado : nil, agora: Date())
            guard let motivo else {
                self.humor.operador(.aprovou, em: Date())
                self.agendarLimpeza()
                await self.coordenador.decidir(p.id, .semDecisao)
                return
            }
            self.falhasDoEnvio[p.id] = motivo
        }
        return true
    }

    /// O cartão decidido sai depois de `Caixa.permanencia`.
    private func agendarLimpeza() {
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(Caixa.permanencia))
            self?.caixa.limpar(agora: Date())
        }
    }

    /// Abre a sessão pelo link; sem link, traz o app do produto (o Codex mora no ChatGPT.app ou no Codex.app).
    private func abrirNoClaude(_ link: URL?, produto: Produto) {
        if let link, NSWorkspace.shared.open(link) { return }
        let nomes: Set<String> = produto == .codex ? ["ChatGPT", "Codex"] : ["Claude"]
        if let app = NSWorkspace.shared.runningApplications.first(where: { nomes.contains($0.localizedName ?? "") }) {
            app.activate()
        } else if produto == .claude {
            NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications/Claude.app"))
        }
    }
}

