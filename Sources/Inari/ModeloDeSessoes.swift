import AppKit
import Foundation
import InariNucleo
import Observation

/// A aba Sessões (INA-F60): itens do kit e sessões do app Claude. Só lê; nada é gravado.
@MainActor @Observable
final class ModeloDeSessoes {
    private(set) var painel = PainelDeSessoes.vazio
    /// `itens/` existia na última releitura: sem ela (kit sem a lista) a aba some.
    private(set) var disponivel = false
    /// Custo por `ItemDoKit.id`, para o detalhe das entregues (o painel só carrega o dos cartões vivos).
    private(set) var custos: [String: CustoDoItem] = [:]

    @ObservationIgnored private let pasta: PastaDeItens
    /// Títulos lidos pela coleta do uso do computador (INA-F73).
    @ObservationIgnored let titulos = TitulosDasSessoes()
    @ObservationIgnored private var vigia: VigiaRecursiva?
    /// Só `sessoes-do-app.json` e `ausente.json`: relê esses dois e reaproveita os itens da última leitura.
    @ObservationIgnored private var vigiaDoApp: VigiaRecursiva?
    @ObservationIgnored private var ultimaLeitura: LeituraDoKit?
    /// Há leitura completa em voo: a leve esperaria por ela e usaria itens velhos, então vira completa.
    @ObservationIgnored private var completaEmVoo = false
    @ObservationIgnored private var releitura: Task<Void, Never>?
    @ObservationIgnored private var geracao = 0
    @ObservationIgnored private var parado = false
    private static let releituraSemEvento: Duration = .seconds(60)

    init(pasta: PastaDeItens = PastaDeItens(raiz: raizDoKit())) {
        self.pasta = pasta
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
        vigiaDoApp?.parar()
        vigiaDoApp = nil
        releitura?.cancel()
        releitura = nil
    }

    func custo(de id: String) -> CustoDoItem? { custos[id] }

    func abrirSessao(_ link: URL) {
        NSWorkspace.shared.open(link)
    }

    private func iniciarVigia() {
        let fila = DispatchQueue(label: "inari.sessoes")
        if vigia == nil {
            let nova = VigiaRecursiva(
                pasta: pasta.raiz, fila: fila,
                filtro: {
                    $0.contains("/itens/") || $0.hasSuffix("/itens") || $0.contains("/custo/")
                        || $0.contains("/perguntas/")
                }
            ) { [weak self] in
                Task { @MainActor in self?.recarregar() }
            }
            if nova.iniciar() { vigia = nova }
        }
        if vigiaDoApp == nil {
            let nova = VigiaRecursiva(
                pasta: pasta.raiz, fila: fila,
                filtro: { $0.hasSuffix("/sessoes-do-app.json") || $0.hasSuffix("/ausente.json") }
            ) { [weak self] in
                Task { @MainActor in self?.recarregarApp() }
            }
            if nova.iniciar() { vigiaDoApp = nova }
        }
    }

    private func recarregarApp() {
        guard let anterior = ultimaLeitura, !completaEmVoo else { return recarregar() }
        geracao += 1
        let minha = geracao
        let pasta = pasta
        Task.detached(priority: .utility) { [weak self] in
            let leitura = pasta.relerAppEAusente(anterior)
            await self?.aplicar(leitura, geracao: minha)
        }
    }

    /// Lê o disco fora da thread principal; uma leitura mais nova que termina antes de uma velha vence pela geração.
    private func recarregar() {
        geracao += 1
        let minha = geracao
        let pasta = pasta
        completaEmVoo = true
        Task.detached(priority: .utility) { [weak self] in
            let existe = pasta.existe
            let leitura = existe ? pasta.ler() : nil
            await self?.aplicar(leitura, geracao: minha, completa: true)
        }
    }

    private func aplicar(_ leitura: LeituraDoKit?, geracao g: Int, completa: Bool = false) {
        guard g == geracao, !parado else { return }
        if completa { completaEmVoo = false }
        ultimaLeitura = leitura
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
final class TitulosDasSessoes: @unchecked Sendable {
    private let trava = NSLock()
    private var guardado: [String: String] = [:]
    var valor: [String: String] {
        get { trava.withLock { guardado } }
        set { trava.withLock { guardado = newValue } }
    }
}
