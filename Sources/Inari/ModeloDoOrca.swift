import AppKit
import Foundation
import InariNucleo
import Observation

/// Perguntas das sessões do Orca, lidas pelo `orca agent list` a cada intervalo, sem hook nenhum.
/// Cada sessão que terminou o turno perguntando (ou parou num pedido do Orca) vira um cartão da caixa.
@MainActor @Observable
final class ModeloDoOrca {
    /// Mais nova primeiro.
    private(set) var cartoes: [CartaoDaCaixa] = []
    /// As sessões do Orca por projeto, para a aba Sessões.
    private(set) var grupos: [GrupoDoOrca] = []
    /// Todas as sessões da última leitura (estado corrigido pelo transcript), para o "Para" da agenda.
    private(set) var agentes: [AgenteDoOrca] = []
    /// Chamado quando a lista muda.
    @ObservationIgnored var aoMudar: () -> Void = {}
    var ligado = false {
        didSet {
            guard iniciado, ligado != oldValue else { return }
            if ligado { comecar() } else { desligar() }
        }
    }

    @ObservationIgnored private var iniciado = false
    @ObservationIgnored private var laco: Task<Void, Never>?
    /// Última mensagem inteira por id de cartão; `nil` guardado = já tentou ler e não veio.
    @ObservationIgnored private var leituras: [String: LeituraDoAgente?] = [:]
    @ObservationIgnored private var worktrees: [String: String] = [:]
    /// Como a resposta de cada cartão cita a pergunta (`Q3 · título`).
    @ObservationIgnored private var trechos: [String: TrechoDaPergunta] = [:]
    /// Sessão do Orca de cada cartão, para responder.
    @ObservationIgnored private var sessoes: [String: String] = [:]
    @ObservationIgnored private var dispensados = Set(UserDefaults.standard.stringArray(forKey: ModeloDoOrca.chave) ?? [])

    private static let chave = "inari.orca.dispensados"
    /// `orca agent list` custa ~1 s de relógio; 6 s não pesa e a pergunta chega logo.
    private static let intervalo: Duration = .seconds(6)
    private static let semOrca: Duration = .seconds(60)

    func iniciar(ligado: Bool) {
        self.ligado = ligado
        iniciado = true
        if ligado { comecar() }
    }

    func parar() {
        iniciado = false
        laco?.cancel()
        laco = nil
    }

    /// Chat: manda o texto à sessão. Aviso (terminal ou pedido na tela do Orca): traz o Orca para a frente.
    func responder(_ cartao: CartaoDaCaixa, com texto: String) async -> Bool {
        guard let sessao = sessoes[cartao.id] else { return false }
        if cartao.resposta == .aviso {
            await abrir(worktree: worktrees[cartao.id])
        } else {
            let completo = trechos[cartao.id].map {
                respostaComReferencia(texto, trecho: $0, seguiu: texto == respostaDaRecomendacao(cartao))
            } ?? texto
            guard let orca = localizarOrca(), await ClienteDoOrca(executavel: orca).enviar(completo, para: sessao)
            else { return false }
        }
        dispensar(cartao)
        return true
    }

    /// Esconde no Inari; a sessão continua como está no Orca.
    func dispensar(_ cartao: CartaoDaCaixa) {
        dispensados.insert(cartao.id)
        UserDefaults.standard.set(dispensados.sorted(), forKey: Self.chave)
        cartoes.removeAll { $0.id == cartao.id }
        aoMudar()
    }

    /// O Orca na frente, já no workspace da sessão quando ele ainda existe.
    func abrir(worktree: String?) async {
        if let worktree, let orca = localizarOrca(), await ClienteDoOrca(executavel: orca).abrir(worktree: worktree) {
            return
        }
        NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications/Orca.app"))
    }

    private func desligar() {
        laco?.cancel()
        laco = nil
        grupos = []
        agentes = []
        guard !cartoes.isEmpty else { return }
        cartoes = []
        aoMudar()
    }

    private func comecar() {
        laco?.cancel()
        laco = Task { [weak self] in
            while !Task.isCancelled {
                guard let orca = localizarOrca() else {
                    try? await Task.sleep(for: Self.semOrca)
                    continue
                }
                let cliente = ClienteDoOrca(executavel: orca)
                if let agentes = await cliente.agentes() {
                    guard !Task.isCancelled, let self else { return }
                    await self.aplicar(agentes, cliente: cliente)
                }
                try? await Task.sleep(for: Self.intervalo)
            }
        }
    }

    private func aplicar(_ lista: [AgenteDoOrca], cliente: ClienteDoOrca) async {
        let agora = Date()
        var agentes: [AgenteDoOrca] = []
        var novos: [CartaoDaCaixa] = []
        var sessoes: [String: String] = [:]
        var worktrees: [String: String] = [:]
        var trechos: [String: TrechoDaPergunta] = [:]
        for bruto in lista {
            var a = bruto
            let candidato = (a.state == "done" || a.esperaNoOrca) && agora.timeIntervalSince(a.atualizadoEm) < janelaDoOrca
            if candidato {
                let leitura: LeituraDoAgente?
                if let lida = leituras[a.idDoCartao] {
                    leitura = lida
                } else {
                    leitura = await cliente.ler(a.orcaSessionId)
                    leituras[a.idDoCartao] = .some(leitura)
                }
                // O `list` segue dizendo `blocked` de terminal já fechado; o transcript diz `done`.
                if a.esperaNoOrca, leitura?.estado == "done" { a = a.comEstado("done") }
                for p in perguntasDoOrca(a, mensagem: leitura?.mensagem, agora: agora)
                where !dispensados.contains(p.cartao.id) {
                    novos.append(p.cartao)
                    sessoes[p.cartao.id] = a.orcaSessionId
                    worktrees[p.cartao.id] = a.worktreeId
                    trechos[p.cartao.id] = p.trecho
                }
            }
            agentes.append(a)
        }
        let novosGrupos = gruposDoOrca(agentes, agora: agora)
        if novosGrupos != grupos { grupos = novosGrupos }
        if agentes != self.agentes { self.agentes = agentes }
        // Esquece o que saiu da lista: o id leva o turno, então não volta.
        let vivos = Set(lista.map(\.idDoCartao))
        leituras = leituras.filter { vivos.contains($0.key) }
        // `…-q2` é a segunda pergunta do mesmo turno: vive enquanto o turno vive.
        let podados = dispensados.filter { d in
            vivos.contains(d) || d.range(of: "-q", options: .backwards).map { vivos.contains(String(d[..<$0.lowerBound])) } == true
        }
        if podados != dispensados {
            dispensados = podados
            UserDefaults.standard.set(dispensados.sorted(), forKey: Self.chave)
        }
        self.sessoes = sessoes
        self.worktrees = worktrees
        self.trechos = trechos
        // Dispensado enquanto as leituras rodavam não volta.
        novos.removeAll { dispensados.contains($0.id) }
        novos.sort { ($0.criadoEm ?? .distantPast) > ($1.criadoEm ?? .distantPast) }
        guard novos != cartoes else { return }
        cartoes = novos
        aoMudar()
    }
}
