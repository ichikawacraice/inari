import AppKit
import Foundation
import InariNucleo
import Observation

/// A aba Sessões (INA-F60, INA-F72): sessões do app Claude por projeto e itens do kit quando ele existe. Só lê.
@MainActor @Observable
final class ModeloDeSessoes {
    private(set) var painel = PainelDeSessoes.vazio
    /// Há o kit (`itens/`) ou a pasta de sessões do app Claude: sem nenhum dos dois a aba some.
    private(set) var disponivel = false
    /// Custo por `ItemDoKit.id`, para o detalhe das entregues (o painel só carrega o dos cartões vivos).
    private(set) var custos: [String: CustoDoItem] = [:]

    /// Desligado (ajuste `sessoesDoAppClaude`), a aba não mostra sessão do app do Claude nenhuma.
    var comAppClaude = true {
        didSet { if comAppClaude != oldValue { recarregar() } }
    }
    @ObservationIgnored private let pasta: PastaDeItens
    @ObservationIgnored private let leitor: LeitorDeSessoesDoAppClaude
    @ObservationIgnored private let conta: @Sendable () -> String?
    /// Títulos lidos pela coleta do uso do computador (INA-F73).
    @ObservationIgnored let titulos = TitulosDasSessoes()
    @ObservationIgnored private var vigia: VigiaRecursiva?
    /// Só `sessoes-do-app.json` e `ausente.json`: relê esses dois (e as sessões do app) e reaproveita os itens.
    @ObservationIgnored private var vigiaDoApp: VigiaRecursiva?
    /// A última leitura **do kit** (com o `app` do kit), para a união seguinte não confundir as próprias com as dele.
    @ObservationIgnored private var ultimaLeitura: LeituraDoKit?
    /// Há leitura completa em voo: a leve esperaria por ela e usaria itens velhos, então vira completa.
    @ObservationIgnored private var completaEmVoo = false
    /// Evento durante a leitura completa: ela roda de novo uma vez ao terminar, em vez de outra em paralelo (INA-F88).
    @ObservationIgnored private var completaPendente = false
    @ObservationIgnored private var releitura: Task<Void, Never>?
    @ObservationIgnored private var geracao = 0
    @ObservationIgnored private var parado = false
    /// Sobe 1 quando o clique numa notificação de entrega pede a seção Entregues aberta e à vista (INA-F91).
    private(set) var pedidosDeEntregues = 0
    /// Avisos novos das donas a cada leitura completa (INA-F91); quem liga decide se mostra.
    @ObservationIgnored var aoAvisar: ([AvisoDeDona]) -> Void = { _ in }
    @ObservationIgnored private let arquivoDoMarcador: URL
    /// Lido do disco na primeira leitura; `nil` antes disso.
    @ObservationIgnored private var marcador: MarcadorDeAvisos?
    @ObservationIgnored private var marcadorLido = false
    /// As sessões do app não têm vigia: relidas a cada 15 s; o kit inteiro, a cada 4 voltas (60 s).
    private static let releituraSemEvento: Duration = .seconds(15)
    private static let voltasPorReleituraCompleta = 4

    init(
        pasta: PastaDeItens = PastaDeItens(raiz: raizDoKit()),
        leitor: LeitorDeSessoesDoAppClaude = LeitorDeSessoesDoAppClaude(
            raiz: PastaDoApp(raiz: PastaDoApp.padrao).sessoes,
            transcritos: FileManager.default.homeDirectoryForCurrentUser
                .appending(path: ".claude/projects", directoryHint: .isDirectory)),
        conta: @escaping @Sendable () -> String? = { (try? PastaDoApp(raiz: PastaDoApp.padrao).contaAtiva()) ?? nil },
        arquivoDoMarcador: URL = Caminhos.avisosDasDonas
    ) {
        self.arquivoDoMarcador = arquivoDoMarcador
        self.pasta = pasta
        self.leitor = leitor
        self.conta = conta
        self.disponivel = pasta.existe || leitor.existe
    }

    func iniciar() {
        parado = false
        iniciarVigia()
        recarregar()
        releitura = Task { [weak self] in
            var volta = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.releituraSemEvento)
                guard !Task.isCancelled, let self else { return }
                volta += 1
                if volta % Self.voltasPorReleituraCompleta == 0 {
                    self.iniciarVigia()
                    self.recarregar()
                } else {
                    self.recarregarApp()
                }
            }
        }
    }

    func parar() {
        parado = true
        completaPendente = false
        vigia?.parar()
        vigia = nil
        vigiaDoApp?.parar()
        vigiaDoApp = nil
        releitura?.cancel()
        releitura = nil
    }

    func custo(de id: String) -> CustoDoItem? { custos[id] }

    func mostrarEntregues() { pedidosDeEntregues += 1 }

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
        let pasta = pasta, leitor = leitor, conta = conta, comApp = comAppClaude
        Task.detached(priority: .utility) { [weak self] in
            let doKit = pasta.relerAppEAusente(anterior)
            let unida = Self.unir(doKit, leitor: leitor, conta: conta, comApp: comApp)
            let painel = montarPainel(unida, agora: Date())
            await self?.aplicar(doKit, unida, painel, geracao: minha)
        }
    }

    /// Lê o disco fora da thread principal; uma leitura mais nova que termina antes de uma velha vence pela geração.
    private func recarregar() {
        if completaEmVoo {
            completaPendente = true
            return
        }
        geracao += 1
        let minha = geracao
        let pasta = pasta, leitor = leitor, conta = conta, comApp = comAppClaude
        completaEmVoo = true
        Task.detached(priority: .utility) { [weak self] in
            let doKit: LeituraDoKit? = (pasta.existe || leitor.existe) ? pasta.ler() : nil
            // O aviso só depende do kit: sai antes da união com as sessões do app, que pode levar dezenas de segundos.
            if let doKit { await self?.avisarDonas(doKit) }
            let unida = doKit.map { Self.unir($0, leitor: leitor, conta: conta, comApp: comApp) }
            // Os estados dependem do relógio: o painel é montado a cada leitura, fora da thread principal.
            let painel = unida.map { montarPainel($0, agora: Date()) }
            await self?.aplicar(doKit, unida, painel, geracao: minha, completa: true)
        }
    }

    /// A leitura do kit com as sessões do app Claude no lugar das do `sessoes-do-app.json` (que só corrige, se fresco).
    private nonisolated static func unir(
        _ doKit: LeituraDoKit, leitor: LeitorDeSessoesDoAppClaude, conta: @Sendable () -> String?, comApp: Bool
    ) -> LeituraDoKit {
        guard comApp else { return doKit.comApp(.nenhuma) }
        let agora = Date()
        return doKit.comApp(
            unirSessoes(proprias: leitor.ler(conta: conta(), agora: agora), doKit: doKit.app, agora: agora))
    }

    private func aplicar(
        _ doKit: LeituraDoKit?, _ leitura: LeituraDoKit?, _ novo: PainelDeSessoes?, geracao g: Int, completa: Bool = false
    ) {
        if completa { completaEmVoo = false }
        // Aplica esta e só depois relê o que chegou durante ela (a releitura muda a geração).
        defer {
            if completa, completaPendente, !parado {
                completaPendente = false
                recarregar()
            }
        }
        guard g == geracao, !parado else { return }
        ultimaLeitura = doKit
        let existe = leitura != nil
        if disponivel != existe { disponivel = existe }
        guard let leitura, let novo else {
            if painel != .vazio { painel = .vazio }
            titulos.valor = [:]
            if !custos.isEmpty { custos = [:] }
            return
        }
        titulos.valor = Dictionary(leitura.app.sessoes.map { ($0.id, $0.titulo) }, uniquingKeysWith: { a, _ in a })
        if custos != leitura.custos { custos = leitura.custos }
        if novo != painel { painel = novo }
    }
}

extension ModeloDeSessoes {
    /// Compara a leitura com o marcador, grava o marcador novo e repassa os avisos (INA-F91).
    /// Leituras fora de ordem não repetem nem perdem aviso: o marcador só avança.
    fileprivate func avisarDonas(_ leitura: LeituraDoKit) {
        guard !parado else { return }
        if !marcadorLido {
            marcadorLido = true
            marcador = (try? Data(contentsOf: arquivoDoMarcador))
                .flatMap { try? JSONDecoder().decode(MarcadorDeAvisos.self, from: $0) }
        }
        let r = avisosDasDonas(itens: leitura.itens, perguntas: leitura.perguntas, marcador: marcador, agora: Date())
        if r.marcador != marcador {
            marcador = r.marcador
            gravarMarcador(r.marcador)
        }
        if !r.avisos.isEmpty { aoAvisar(r.avisos) }
    }

    private func gravarMarcador(_ m: MarcadorDeAvisos) {
        guard let dados = try? JSONEncoder().encode(m) else { return }
        try? FileManager.default.createDirectory(
            at: arquivoDoMarcador.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? dados.write(to: arquivoDoMarcador, options: .atomic)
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
