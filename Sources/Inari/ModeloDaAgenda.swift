import AppKit
import Foundation
import InariNucleo
import Observation

/// Liga a `Agenda` ao app: relógio, despertar do Mac, disco e envio em série (INA-F57).
@MainActor @Observable
final class ModeloDaAgenda {
    private(set) var pedidos: [PedidoAgendado] = []
    private(set) var avisos: [AvisoDaAgenda] = []
    /// Lembretes rápidos: os pendentes vão à lista da aba; os `naTela` viram cartão na ilha.
    private(set) var lembretes: [LembreteRapido] = []
    /// Última mudança de `pedidos` ou `avisos`: entra na trava de clique.
    private(set) var mudouEm = Date.distantPast
    /// A hora em que a cota renova (com margem); o app atualiza. `nil` desliga "Quando a cota renovar".
    var renovacaoDaCota: Date?
    /// Chamado quando um aviso novo chega (a ilha abre).
    @ObservationIgnored var aoAvisar: (() -> Void)?
    /// Chamado com os lembretes rápidos que acabaram de vencer.
    @ObservationIgnored var aoLembrar: (([LembreteRapido]) -> Void)?

    @ObservationIgnored private let enviador: any EnviaMensagem
    @ObservationIgnored private let criador: any CriaSessao
    @ObservationIgnored private let orca: any EnviaAoOrca
    @ObservationIgnored private let arquivo: URL
    @ObservationIgnored private var agenda = Agenda()
    @ObservationIgnored private var enviando = false
    @ObservationIgnored private var relogio: Task<Void, Never>?
    @ObservationIgnored private var observadorDeDespertar: NSObjectProtocol?

    @ObservationIgnored private let gravador: @Sendable (Data, URL) throws -> Void

    init(
        enviador: any EnviaMensagem, criador: any CriaSessao, orca: any EnviaAoOrca = EnviadorDoOrca(), arquivo: URL,
        gravador: @escaping @Sendable (Data, URL) throws -> Void = ModeloDaAgenda.gravarComRename
    ) {
        self.orca = orca
        self.enviador = enviador
        self.criador = criador
        self.arquivo = arquivo
        self.gravador = gravador
    }

    /// Lê a agenda do disco (o `iniciar` usa; o teste chama direto, sem ligar relógio nem observador).
    func carregar() {
        agenda = lerDoDisco()
    }

    func iniciar() {
        guard relogio == nil else { return }
        carregar()
        let antes = Set(agenda.avisos.map(\.id))
        agenda.recuperarAoAbrir()
        let recuperou = agenda.avisos.contains { !antes.contains($0.id) }
        mudou()
        if recuperou { aoAvisar?() }
        relogio = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                self?.passo(agora: Date())
            }
        }
        observadorDeDespertar = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.passo(agora: Date()) }
        }
        passo(agora: Date())
    }

    func parar() {
        relogio?.cancel()
        relogio = nil
        if let observadorDeDespertar {
            NSWorkspace.shared.notificationCenter.removeObserver(observadorDeDespertar)
        }
        observadorDeDespertar = nil
    }

    /// `nil` = agendou.
    func agendar(texto: String, destino: DestinoDoPedido, quando: QuandoDoPedido) -> RecusaDoAgendamento? {
        let agora = Date()
        let pedido = PedidoAgendado(
            texto: texto.trimmingCharacters(in: .whitespacesAndNewlines), destino: destino, quando: quando,
            criadoEm: agora)
        do {
            try agenda.agendar(pedido, agora: agora)
        } catch {
            return error
        }
        guard mudou() else {
            agenda.cancelar(pedido.id)
            pedidos = agenda.pedidos
            return .semDisco
        }
        return nil
    }

    func cancelar(_ id: UUID) {
        guard let removido = agenda.pedidos.first(where: { $0.id == id }), agenda.cancelar(id) else { return }
        if !mudou() {
            // Sem disco: o pedido continua na lista, como está gravado.
            agenda.desfazerVencimento([removido])
            pedidos = agenda.pedidos
        }
    }

    func dispensar(_ id: AvisoDaAgenda.ID) {
        guard avisos.contains(where: { $0.id == id }) else { return }
        agenda.dispensar(id)
        mudou()
    }

    // MARK: - Lembretes rápidos

    /// `nil` = guardou; senão a mensagem curta da recusa.
    func lembrar(_ frase: String) -> String? {
        let lido: LembreteInterpretado
        switch interpretarLembrete(frase, agora: Date()) {
        case .success(let l): lido = l
        case .failure(let recusa): return recusa.mensagem
        }
        let novo = LembreteRapido(texto: lido.texto, hora: lido.hora)
        agenda.lembrar(novo)
        guard mudou() else {
            agenda.concluirLembrete(novo.id)
            lembretes = agenda.lembretes
            return tr("Não consegui gravar o lembrete", "Could not save the reminder")
        }
        return nil
    }

    /// "Feito" no cartão ou "Cancelar" na lista.
    func concluirLembrete(_ id: UUID) {
        agenda.concluirLembrete(id)
        mudou()
    }

    func adiarLembrete(_ id: UUID) {
        agenda.adiarLembrete(id, agora: Date())
        mudou()
    }

    // MARK: - Relógio

    func passo(agora: Date) {
        let lembrados = agenda.lembretesVencidos(agora: agora)
        if !lembrados.isEmpty {
            mudou()
            aoLembrar?(lembrados)
        }
        guard !enviando else { return }
        var vencidos = agenda.vencidos(agora: agora)
        guard !vencidos.isEmpty else { return }
        // Sai da lista e é gravado antes do envio: nunca duas vezes.
        // Sem gravar "em envio", nada sai: os pedidos voltam à lista (o perdido só vira aviso, sem gravação).
        if !mudou() {
            agenda.desfazerVencimento(vencidos.filter { !$0.perdido }.map(\.pedido))
            vencidos = vencidos.filter(\.perdido)
            pedidos = agenda.pedidos
            guard !vencidos.isEmpty else { return }
        }
        enviando = true
        let enviador = enviador
        let criador = criador
        let orca = orca
        Task { [weak self] in
            for v in vencidos {
                guard !v.perdido else {
                    self?.avisar(textoDoVencimento(v, resultado: nil, agora: Date(), fuso: .current), enviado: false)
                    continue
                }
                let resultado: ResultadoDoEnvio
                switch v.pedido.destino {
                case .sessao(let id, _):
                    resultado = await enviador.enviar(v.pedido.texto, para: id)
                case .novaSessao(let pasta):
                    resultado = await criador.criar(v.pedido.texto, naPasta: pasta)
                case .orca(let sessao, _):
                    resultado = await orca.enviar(v.pedido.texto, sessao: sessao)
                case .novaNoOrca(let worktree, _, let agente):
                    resultado = await orca.lancar(v.pedido.texto, worktree: worktree, agente: agente)
                }
                self?.concluir(v, resultado)
            }
            self?.enviando = false
        }
    }

    private func concluir(_ v: Vencimento, _ resultado: ResultadoDoEnvio) {
        switch resultado {
        case .ocupado, .rascunho, .naoAchou:
            // `devolver` também tira de `emEnvio`; `false` = esgotou as tentativas.
            if agenda.devolver(v.pedido, agora: Date()) {
                mudou()
                return
            }
        case .enviou, .semPermissao, .sessaoInvalida, .semConfirmacao:
            agenda.concluirEnvio(v.pedido.id)
        }
        avisar(textoDoVencimento(v, resultado: resultado, agora: Date(), fuso: .current), enviado: resultado == .enviou)
    }

    private func avisar(_ texto: String, enviado: Bool) {
        agenda.avisar(texto, enviado: enviado)
        mudou()
        aoAvisar?()
    }

    // MARK: - Disco

    @discardableResult
    private func mudou() -> Bool {
        pedidos = agenda.pedidos
        avisos = agenda.avisos
        lembretes = agenda.lembretes
        mudouEm = Date()
        return gravar()
    }

    /// Arquivo ausente = agenda vazia. Arquivo que não decodifica vai para `agenda.json.bak` (substitui um antigo).
    private func lerDoDisco() -> Agenda {
        guard let dados = try? Data(contentsOf: arquivo) else { return Agenda() }
        if let lida = Agenda.decodificar(dados) { return lida }
        let fm = FileManager.default
        let bak = URL(fileURLWithPath: arquivo.path + ".bak")
        try? fm.removeItem(at: bak)
        try? fm.moveItem(at: arquivo, to: bak)
        return Agenda()
    }

    /// Devolve `false` quando o disco falhou: a lista segue na memória, mas quem depende da gravação decide o que fazer.
    private func gravar() -> Bool {
        do {
            try gravador(agenda.codificar(), arquivo)
            return true
        } catch {
            return false
        }
    }

    /// Pasta 0700, temporário 0600 + `rename`; lança se não conseguiu gravar.
    nonisolated static func gravarComRename(_ dados: Data, _ arquivo: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(
            at: arquivo.deletingLastPathComponent(), withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        let tmp = URL(fileURLWithPath: arquivo.path + ".tmp")
        do {
            try dados.write(to: tmp)
            try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: tmp.path)
            if rename(tmp.path, arquivo.path) != 0 {
                let codigo = errno
                throw POSIXError(POSIXErrorCode(rawValue: codigo) ?? .EIO)
            }
        } catch {
            try? fm.removeItem(at: tmp)
            throw error
        }
    }
}
