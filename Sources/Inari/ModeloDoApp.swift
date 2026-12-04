import AppKit
import Foundation
import InariNucleo
import Observation

@MainActor @Observable
final class ModeloDoApp {
    var pendencias: [Pendencia] = [] {
        didSet {
            humor.pendenciasMudaram(para: pendencias.count)
            if chegada.chegou(pendencias.map(\.id)) {
                pedirParaAbrir()
                if ajustes.som { NSSound(named: "Tink")?.play() }
            }
        }
    }
    /// O que a ilha desenha: pendências mais os cartões recém-decididos, e a trava de clique.
    private(set) var caixa = Caixa()
    /// Ajustes do operador; cada mudança é gravada em `UserDefaults`.
    var ajustes: AjustesDoInari = ModeloDoApp.carregarAjustes() {
        didSet {
            Self.gravar(ajustes)
            repassarLimiteDaSugestao()
        }
    }
    /// Lembretes na tela, na ordem do vencimento.
    var lembretes: [TipoDeLembrete] = [] {
        didSet { if lembretes != oldValue { lembretesMudaramEm = Date() } }
    }
    /// Última mudança da lista de lembretes: entra na trava de clique dos cartões.
    private(set) var lembretesMudaramEm = Date.distantPast
    /// Sobe 1 a cada aviso novo, lembrete novo ou aviso de cota; a janela da ilha observa.
    private(set) var pedidosDeAbrir = 0
    /// `.contas` quando o pedido é de cota; `nil` nos outros.
    private(set) var abaPedida: Aba?
    /// A janela de configurações liga aqui (Tarefa 10).
    @ObservationIgnored var abrirConfiguracoes: () -> Void = {}
    var humor = HumorDaRaposinha()
    /// Preenchido quando o servidor do socket não sobe.
    var erroDeCanal: String?
    let contas = ModeloDeContas()

    @ObservationIgnored private let coordenador = Coordenador()
    @ObservationIgnored private var servidor: ServidorDeSocket?
    @ObservationIgnored private var espelho: Task<Void, Never>?
    @ObservationIgnored private var chegada = ChegadaDeAvisos()
    @ObservationIgnored private var relogio: RelogioDeLembretes?
    @ObservationIgnored private var avisoDeCotaVisto: String?
    @ObservationIgnored private var sugestaoVista: SugestaoDeTroca?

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
        max(caixa.ultimaMudanca ?? .distantPast, lembretesMudaramEm, sugestaoMudouEm)
    }
    /// Última vez que o cartão da troca sugerida entrou ou saiu: entra na trava de clique.
    private(set) var sugestaoMudouEm = Date.distantPast

    var avisosNaTela: Int { pendencias.count + lembretes.count + (contas.sugestao == nil ? 0 : 1) }

    /// A cota da conta em uso, na pílula; `nil` com o ajuste desligado ou sem conta nenhuma.
    var cotaNaBarra: CotaDaBarra? { ajustes.mostrarCota ? cotaDaBarra(contas.linhas) : nil }

    var larguraDaPilula: CGFloat { larguraFechada(comAviso: avisosNaTela > 0, comCota: cotaNaBarra != nil) }

    func pedirParaAbrir(aba: Aba? = nil) {
        abaPedida = aba
        pedidosDeAbrir += 1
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

    private func repassarLimiteDaSugestao() {
        contas.limiteDaSugestao = ajustes.sugerirTroca ? Double(ajustes.limiteDeTroca) : nil
    }

    /// Reage a cada aviso de cota ou sugestão de troca nova e se rearma. Os dois juntos: abre em "Precisa de você",
    /// onde está o cartão da sugestão.
    private func observarAvisoDeCota() {
        let (aviso, sugestao) = withObservationTracking {
            (contas.aviso, contas.sugestao)
        } onChange: { [weak self] in
            Task { @MainActor in self?.observarAvisoDeCota() }
        }
        let avisoNovo = aviso != avisoDeCotaVisto && aviso != nil
        let sugestaoNova = sugestao != sugestaoVista && sugestao != nil
        avisoDeCotaVisto = aviso
        if sugestao != sugestaoVista { sugestaoMudouEm = Date() }
        sugestaoVista = sugestao
        if sugestaoNova {
            pedirParaAbrir()
        } else if avisoNovo {
            pedirParaAbrir(aba: .contas)
        }
    }

    func iniciar() {
        contas.aoAtualizar = { [weak self] in self?.atualizarTristeza() }
        repassarLimiteDaSugestao()
        contas.iniciar()
        observarAvisoDeCota()
        let relogio = RelogioDeLembretes(modelo: self)
        self.relogio = relogio
        relogio.iniciar()
        let coordenador = coordenador
        let servidor = ServidorDeSocket(
            caminho: Caminhos.socket,
            aoReceber: { await coordenador.receber($0) },
            aoCair: { await coordenador.abandonar($0) })
        do {
            try servidor.iniciar()
            self.servidor = servidor
        } catch {
            erroDeCanal = "Não consegui abrir o canal com o Claude: \(error.localizedDescription)"
        }
        espelho = Task { [weak self] in
            for await lista in await coordenador.observar() {
                guard let self else { return }
                self.pendencias = lista
                self.caixa.receber(lista, agora: Date())
            }
        }
    }

    func parar() {
        contas.parar()
        relogio?.parar()
        espelho?.cancel()
        servidor?.parar()
    }

    /// A raposinha fica triste com a cota da conta ativa perto do fim ou sem leitura.
    private func atualizarTristeza() {
        humor.cotaMudou(perto: contas.cotaPerto)
    }

    /// Clique num botão do cartão. `mudouEm`: última mudança do que estava sob o cursor (painel ou balão);
    /// dentro da trava o clique é ignorado e devolve `false`. Pendência que já sumiu: o coordenador ignora.
    @discardableResult
    func agir(_ acao: Acao, em p: Pendencia, escolhas: [String: [String]] = [:], mudouEm: Date?) -> Bool {
        let agora = Date()
        guard aceitaClique(agora: agora, ultimaMudanca: mudouEm) else { return false }
        if acao == .abrirNoClaude { abrirNoClaude(linkDaSessao(p.sessaoDoApp)) }
        guard let decisao = decisao(para: acao, em: p, escolhas: escolhas) else { return true }
        caixa.decidido(p.id, Desfecho(acao), agora: agora)
        agendarLimpeza()
        let coordenador = coordenador
        Task { await coordenador.decidir(p.id, decisao) }
        return true
    }

    /// O cartão decidido sai depois de `Caixa.permanencia`.
    private func agendarLimpeza() {
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(Caixa.permanencia))
            self?.caixa.limpar(agora: Date())
        }
    }

    private func abrirNoClaude(_ link: URL?) {
        if let link, NSWorkspace.shared.open(link) { return }
        if let app = NSWorkspace.shared.runningApplications.first(where: { $0.localizedName == "Claude" }) {
            app.activate()
        } else {
            NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications/Claude.app"))
        }
    }
}
