import Foundation
import InariNucleo
import Observation

/// As perguntas do kit `orquestracao` (INA-F36): lista, aviso "N perguntas pendentes" e as três gravações
/// (responder, aceitar a recomendação, dispensar). O Inari só lê e responde; quem cria e numera é o kit.
@MainActor @Observable
final class ModeloDePerguntas {
    /// Abertas por sigla. A decidida aqui sai na hora da gravação, sem esperar a releitura (INA-F76).
    private(set) var grupos: [GrupoDePerguntas] = []
    /// `perguntas/` existia na última releitura: sem ela (kit não instalado) a aba e o aviso somem.
    private(set) var disponivel = false
    private(set) var aviso: AvisoDePerguntas?
    /// Falha ao gravar uma resposta.
    var erro: String?
    /// Última mudança da lista: entra na trava de clique.
    private(set) var mudouEm = Date.distantPast

    var abertas: Int { grupos.reduce(0) { $0 + $1.perguntas.count } }

    var textoDoAviso: String? { aviso.map { textoDoAvisoDePerguntas($0.quantidade) } }

    @ObservationIgnored private let pasta: PastaDePerguntas
    @ObservationIgnored private var regra = RegraDoAvisoDePerguntas()
    @ObservationIgnored private var vigia: VigiaRecursiva?
    @ObservationIgnored private var releitura: Task<Void, Never>?
    @ObservationIgnored private var fimDoAviso: Task<Void, Never>?
    @ObservationIgnored private var geracao = 0
    @ObservationIgnored private var parado = false
    /// Chamado quando a aba passa a existir ou deixa de existir (a caixa esconde os cartões do kit com ela).
    @ObservationIgnored var aoMudarDisponivel: ((Bool) -> Void)?
    /// Pergunta aberta que não estava na leitura anterior (não na primeira leitura com o kit) (INA-F92).
    @ObservationIgnored var aoChegarPergunta: (() -> Void)?
    /// O operador respondeu ou aceitou a recomendação pelo Inari; dispensar não conta (INA-F92).
    @ObservationIgnored var aoResponder: (() -> Void)?
    @ObservationIgnored private var jaLeu = false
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
        }
        if aviso != regra.aviso { aviso = regra.aviso }
        agendarFimDoAviso()
        if existe {
            let conhecidos = Set(grupos.flatMap(\.perguntas).map(\.id))
            if jaLeu, lidas.contains(where: { !conhecidos.contains($0.id) }) { aoChegarPergunta?() }
            jaLeu = true
        } else {
            jaLeu = false
        }
        let novos = agruparPorSigla(lidas)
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
        gravar(p, aoGravar: aoResponder) { try $0.responder(p, com: respostaPadraoDoKit, agora: $1) }
    }

    func responder(_ p: PerguntaDoKit, com texto: String) {
        let limpo = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpo.isEmpty else { return }
        gravar(p, aoGravar: aoResponder) { try $0.responder(p, com: limpo, agora: $1) }
    }

    func dispensar(_ p: PerguntaDoKit) {
        gravar(p) { try $0.dispensar(p, agora: $1) }
    }

    /// Dentro da trava de 500 ms ou fora da lista: nada. Gravada, sai da lista na hora; a releitura que vem
    /// depois já lê o disco gravado (e descarta pela geração a leitura velha em voo). Pergunta que já não está
    /// aberta no disco (respondida pela página ou pela CLI) sai do mesmo jeito, sem erro. Falha: fica, com aviso.
    private func gravar(_ p: PerguntaDoKit, aoGravar: (() -> Void)? = nil, _ escrever: (PastaDePerguntas, Date) throws -> ResultadoDaGravacao) {
        let agora = Date()
        guard aceitaClique(agora: agora, ultimaMudanca: mudouEm),
            grupos.contains(where: { $0.perguntas.contains { $0.id == p.id } })
        else { return }
        do {
            _ = try escrever(pasta, agora)
        } catch {
            self.erro = tr("Não consegui gravar a resposta de \(p.rotulo): \(error.localizedDescription)", "Could not save the answer for \(p.rotulo): \(error.localizedDescription)")
            return
        }
        erro = nil
        grupos = agruparPorSigla(grupos.flatMap(\.perguntas).filter { $0.id != p.id })
        mudouEm = agora
        aoGravar?()
        recarregar()
    }
}
