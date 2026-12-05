import AppKit
import Foundation
import InariNucleo
import Observation

/// A aba Sessões (INA-F60): itens do kit, sessões do app Claude e uso do computador. Só lê; nada é gravado.
@MainActor @Observable
final class ModeloDeSessoes {
    private(set) var painel = PainelDeSessoes.vazio
    /// `itens/` existia na última releitura: sem ela (kit sem a lista) a aba some.
    private(set) var disponivel = false
    private(set) var uso: AmostraDeUso?
    /// Custo por `ItemDoKit.id`, para o detalhe das entregues (o painel só carrega o dos cartões vivos).
    private(set) var custos: [String: CustoDoItem] = [:]
    var usoAberto = false {
        didSet { if usoAberto != oldValue { atualizarColetaDeUso() } }
    }

    @ObservationIgnored private let pasta: PastaDeItens
    @ObservationIgnored private let titulos = TitulosDasSessoes()
    @ObservationIgnored private let coleta: ColetaDeUso
    @ObservationIgnored private var vigia: VigiaRecursiva?
    @ObservationIgnored private var releitura: Task<Void, Never>?
    @ObservationIgnored private var tarefaDeUso: Task<Void, Never>?
    @ObservationIgnored private var geracao = 0
    @ObservationIgnored private var parado = false
    @ObservationIgnored private var visivel = false
    private static let releituraSemEvento: Duration = .seconds(60)
    private static let intervaloDoUso: Duration = .seconds(5)

    init(pasta: PastaDeItens = PastaDeItens(raiz: raizDoKit())) {
        self.pasta = pasta
        let titulos = titulos
        self.coleta = ColetaDeUso(lerTitulos: { titulos.valor })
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
        releitura = nil
        tarefaDeUso?.cancel()
        tarefaDeUso = nil
    }

    func custo(de id: String) -> CustoDoItem? { custos[id] }

    func abrirSessao(_ link: URL) {
        NSWorkspace.shared.open(link)
    }

    /// A view chama com `true` ao aparecer e `false` ao sumir: a coleta só roda com a seção aberta e à vista.
    func coletarUso(visivel: Bool) {
        self.visivel = visivel
        atualizarColetaDeUso()
    }

    private func atualizarColetaDeUso() {
        tarefaDeUso?.cancel()
        tarefaDeUso = nil
        guard visivel, usoAberto, !parado else { return }
        let coleta = coleta
        tarefaDeUso = Task { [weak self] in
            while !Task.isCancelled {
                let amostra = await coleta.amostra()
                guard !Task.isCancelled, let self else { return }
                if self.uso != amostra { self.uso = amostra }
                try? await Task.sleep(for: Self.intervaloDoUso)
            }
        }
    }

    private func iniciarVigia() {
        guard vigia == nil else { return }
        let nova = VigiaRecursiva(
            pasta: pasta.raiz, fila: DispatchQueue(label: "inari.sessoes"),
            filtro: {
                $0.contains("/itens/") || $0.hasSuffix("/itens") || $0.contains("/custo/")
                    || $0.contains("/perguntas/") || $0.hasSuffix("/sessoes-do-app.json")
                    || $0.hasSuffix("/ausente.json")
            }
        ) { [weak self] in
            Task { @MainActor in self?.recarregar() }
        }
        if nova.iniciar() { vigia = nova }
    }

    /// Lê o disco fora da thread principal; uma leitura mais nova que termina antes de uma velha vence pela geração.
    private func recarregar() {
        geracao += 1
        let minha = geracao
        let pasta = pasta
        Task.detached(priority: .utility) { [weak self] in
            let existe = pasta.existe
            let leitura = existe ? pasta.ler() : nil
            await self?.aplicar(leitura, geracao: minha)
        }
    }

    private func aplicar(_ leitura: LeituraDoKit?, geracao g: Int) {
        guard g == geracao, !parado else { return }
        let existe = leitura != nil
        if disponivel != existe { disponivel = existe }
        guard let leitura else {
            if painel != .vazio { painel = .vazio }
            titulos.valor = [:]
            if !custos.isEmpty { custos = [:] }
            return
        }
        titulos.valor = Dictionary(leitura.app.sessoes.map { ($0.id, $0.titulo) }, uniquingKeysWith: { a, _ in a })
        if custos != leitura.custos { custos = leitura.custos }
        // Os estados dependem do relógio: recalcula a cada leitura, mesmo sem evento.
        let novo = montarPainel(leitura, agora: Date())
        if novo != painel { painel = novo }
    }
}

/// Id da sessão → título, lido pela coleta do uso (fora da thread principal).
private final class TitulosDasSessoes: @unchecked Sendable {
    private let trava = NSLock()
    private var guardado: [String: String] = [:]
    var valor: [String: String] {
        get { trava.withLock { guardado } }
        set { trava.withLock { guardado = newValue } }
    }
}
