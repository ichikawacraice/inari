import Foundation
import InariNucleo
import Observation

/// As perguntas do kit `orquestracao` (INA-F36): lista, aviso "N perguntas pendentes" e as três gravações
/// (responder, aceitar a recomendação, dispensar). O Inari só lê e responde; quem cria e numera é o kit.
@MainActor @Observable
final class ModeloDePerguntas {
    /// Abertas por sigla, mais as recém-decididas, que ficam `Caixa.permanencia` no lugar.
    private(set) var grupos: [GrupoDePerguntas] = []
    /// `perguntas/` existia na última releitura: sem ela (kit não instalado) a aba e o aviso somem.
    private(set) var disponivel = false
    private(set) var aviso: AvisoDePerguntas?
    /// Falha ao gravar uma resposta.
    var erro: String?
    /// `PerguntaDoKit.id` → "Respondida" | "Dispensada" (já no idioma do app).
    private(set) var desfechos: [String: String] = [:]
    /// Última mudança da lista: entra na trava de clique.
    private(set) var mudouEm = Date.distantPast

    /// Abertas de verdade, sem as recém-decididas.
    var abertas: Int {
        grupos.reduce(0) { $0 + $1.perguntas.filter { desfechos[$0.id] == nil }.count }
    }

    var textoDoAviso: String? { aviso.map { textoDoAvisoDePerguntas($0.quantidade) } }

    @ObservationIgnored private let pasta: PastaDePerguntas
    @ObservationIgnored private var regra = RegraDoAvisoDePerguntas()
    @ObservationIgnored private var decididas: [String: PerguntaDoKit] = [:]
    @ObservationIgnored private var vigia: VigiaRecursiva?
    @ObservationIgnored private var releitura: Task<Void, Never>?
    @ObservationIgnored private var fimDoAviso: Task<Void, Never>?
    @ObservationIgnored private var geracao = 0
    @ObservationIgnored private var parado = false
    /// Chamado quando a aba passa a existir ou deixa de existir (a caixa esconde os cartões do kit com ela).
    @ObservationIgnored var aoMudarDisponivel: ((Bool) -> Void)?
    /// Sem evento de pasta: cobre o kit instalado depois do Inari, o `siglas.json` e a vigia que não subiu.
    private static let releituraSemEvento: Duration = .seconds(60)

    init(pasta: PastaDePerguntas = PastaDePerguntas(raiz: raizDoKit())) {
        self.pasta = pasta
        // Já no init (um `stat`): a caixa lê antes da primeira releitura e precisa saber se esconde os do kit.
        self.disponivel = pasta.existe
    }

    func iniciar() {
        parado = false
        iniciarVigia()
        recarregar()
        releitura = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.releituraSemEvento)
                guard !Task.isCancelled, let self else { return }
                self.iniciarVigia()
                self.recarregar()
            }
        }
    }

    func parar() {
        parado = true
        vigia?.parar()
        vigia = nil
        releitura?.cancel()
        fimDoAviso?.cancel()
    }

    /// Sobe a vigia se ainda não subiu e a raiz já existe (ela nunca cria a pasta).
    private func iniciarVigia() {
        guard vigia == nil else { return }
        let nova = VigiaRecursiva(
            pasta: pasta.raiz, fila: DispatchQueue(label: "inari.perguntas"),
            filtro: { $0.contains("/perguntas/") || $0.hasSuffix("/perguntas") }
        ) { [weak self] in
            Task { @MainActor in self?.recarregar() }
        }
        if nova.iniciar() { vigia = nova }
    }

    /// Lê o disco fora da thread principal (a pasta só cresce) e aplica o resultado aqui. Uma leitura mais
    /// nova que termina antes de uma velha vence: a velha é descartada pela geração.
    private func recarregar() {
        geracao += 1
        let minha = geracao
        let pasta = pasta
        Task.detached(priority: .utility) { [weak self] in
            let existe = pasta.existe
            let lidas = existe ? pasta.abertas() : []
            await self?.aplicar(existe: existe, lidas: lidas, geracao: minha)
        }
    }

    private func aplicar(existe: Bool, lidas: [PerguntaDoKit], geracao g: Int) {
        guard g == geracao, !parado else { return }
        if disponivel != existe {
            disponivel = existe
            aoMudarDisponivel?(existe)
        }
        if existe {
            regra.contagem(lidas.count, agora: Date())
        } else {
            // Kit sumiu: aviso fora e regra zerada; se ele reaparecer, a primeira leitura vale como a do início.
            regra = RegraDoAvisoDePerguntas()
            decididas = [:]
            desfechos = [:]
        }
        if aviso != regra.aviso { aviso = regra.aviso }
        agendarFimDoAviso()
        let ids = Set(lidas.map(\.id))
        let mantidas = decididas.values.filter { !ids.contains($0.id) }
        let novos = agruparPorSigla(lidas + mantidas)
        guard novos != grupos else { return }
        grupos = novos
        mudouEm = Date()
    }

    /// Passados os 5 s o aviso sai sozinho, sem esperar a próxima releitura.
    private func agendarFimDoAviso() {
        fimDoAviso?.cancel()
        fimDoAviso = nil
        guard let ate = aviso?.ateQuando else { return }
        fimDoAviso = Task { [weak self] in
            let espera = ate.timeIntervalSinceNow
            if espera > 0 { try? await Task.sleep(for: .seconds(espera)) }
            guard !Task.isCancelled, let self else { return }
            self.regra.tempo(Date())
            if self.aviso != self.regra.aviso { self.aviso = self.regra.aviso }
            self.agendarFimDoAviso()
        }
    }

    // MARK: - Gravação

    func aceitarRecomendacao(_ p: PerguntaDoKit) {
        guard let rec = p.recomendacao, !rec.isEmpty else { return }
        gravar(p, desfecho: tr("Respondida", "Answered")) { try $0.responder(p, com: respostaPadraoDoKit, agora: $1) }
    }

    func responder(_ p: PerguntaDoKit, com texto: String) {
        let limpo = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpo.isEmpty else { return }
        gravar(p, desfecho: tr("Respondida", "Answered")) { try $0.responder(p, com: limpo, agora: $1) }
    }

    func dispensar(_ p: PerguntaDoKit) {
        gravar(p, desfecho: tr("Dispensada", "Dismissed")) { try $0.dispensar(p, agora: $1) }
    }

    /// Dentro da trava de 500 ms, já decidida ou fora da lista: nada. Pergunta que já não está aberta no disco
    /// (respondida pela página ou pela CLI) some na releitura, sem erro.
    private func gravar(
        _ p: PerguntaDoKit, desfecho: String,
        _ escrever: (PastaDePerguntas, Date) throws -> ResultadoDaGravacao
    ) {
        let agora = Date()
        guard aceitaClique(agora: agora, ultimaMudanca: mudouEm), desfechos[p.id] == nil,
            grupos.contains(where: { $0.perguntas.contains { $0.id == p.id } })
        else { return }
        do {
            switch try escrever(pasta, agora) {
            case .gravada:
                erro = nil
                decididas[p.id] = p
                desfechos[p.id] = desfecho
                mudouEm = agora
                let id = p.id
                Task { [weak self] in
                    try? await Task.sleep(for: .seconds(Caixa.permanencia))
                    self?.decididas[id] = nil
                    self?.desfechos[id] = nil
                    self?.recarregar()
                }
            case .jaNaoEstaAberta, .sumiu:
                erro = nil
                recarregar()
            }
        } catch {
            self.erro = tr("Não consegui gravar a resposta de \(p.rotulo): \(error.localizedDescription)", "Could not save the answer for \(p.rotulo): \(error.localizedDescription)")
        }
    }
}
