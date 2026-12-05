import AppKit
import Foundation
import InariNucleo
import Observation

/// Um resultado de pedido agendado, no cartão de "Precisa de você" até o operador clicar "Ok".
struct AvisoDaAgenda: Identifiable, Equatable {
    let id = UUID()
    let texto: String
    let enviado: Bool
}

/// Liga a `Agenda` ao app: relógio, despertar do Mac, disco e envio em série (INA-F57).
@MainActor @Observable
final class ModeloDaAgenda {
    private(set) var pedidos: [PedidoAgendado] = []
    private(set) var avisos: [AvisoDaAgenda] = []
    /// Última mudança de `pedidos` ou `avisos`: entra na trava de clique.
    private(set) var mudouEm = Date.distantPast
    /// A hora em que a cota renova (com margem); o app atualiza. `nil` desliga "Quando a cota renovar".
    @ObservationIgnored var renovacaoDaCota: Date?
    /// Chamado quando um aviso novo chega (a ilha abre).
    @ObservationIgnored var aoAvisar: (() -> Void)?

    @ObservationIgnored private let enviador: any EnviaMensagem
    @ObservationIgnored private let criador: any CriaSessao
    @ObservationIgnored private let arquivo: URL
    @ObservationIgnored private var agenda = Agenda()
    @ObservationIgnored private var enviando = false
    @ObservationIgnored private var relogio: Task<Void, Never>?
    @ObservationIgnored private var observadorDeDespertar: NSObjectProtocol?

    init(enviador: any EnviaMensagem, criador: any CriaSessao, arquivo: URL) {
        self.enviador = enviador
        self.criador = criador
        self.arquivo = arquivo
    }

    func iniciar() {
        guard relogio == nil else { return }
        if let dados = try? Data(contentsOf: arquivo), let lida = Agenda.decodificar(dados) { agenda = lida }
        pedidos = agenda.pedidos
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
        mudou()
        return nil
    }

    func cancelar(_ id: UUID) {
        guard agenda.cancelar(id) else { return }
        mudou()
    }

    func dispensar(_ id: AvisoDaAgenda.ID) {
        guard avisos.contains(where: { $0.id == id }) else { return }
        avisos.removeAll { $0.id == id }
        mudouEm = Date()
    }

    // MARK: - Relógio

    private func passo(agora: Date) {
        guard !enviando else { return }
        let vencidos = agenda.vencidos(agora: agora)
        guard !vencidos.isEmpty else { return }
        // Sai da lista e é gravado antes do envio: nunca duas vezes.
        mudou()
        enviando = true
        let enviador = enviador
        let criador = criador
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
                }
                self?.concluir(v, resultado)
            }
            self?.enviando = false
        }
    }

    private func concluir(_ v: Vencimento, _ resultado: ResultadoDoEnvio) {
        switch resultado {
        case .ocupado, .rascunho, .naoAchou:
            if agenda.devolver(v.pedido, agora: Date()) {
                mudou()
                return
            }
            mudou()
        case .enviou, .semPermissao, .sessaoInvalida:
            break
        }
        avisar(textoDoVencimento(v, resultado: resultado, agora: Date(), fuso: .current), enviado: resultado == .enviou)
    }

    private func avisar(_ texto: String, enviado: Bool) {
        avisos.append(AvisoDaAgenda(texto: texto, enviado: enviado))
        mudouEm = Date()
        aoAvisar?()
    }

    // MARK: - Disco

    private func mudou() {
        pedidos = agenda.pedidos
        mudouEm = Date()
        gravar()
    }

    /// Temporário 0600 + `rename`. Erro de gravação é ignorado: a lista segue na memória.
    private func gravar() {
        let dados = agenda.codificar()
        let fm = FileManager.default
        try? fm.createDirectory(
            at: arquivo.deletingLastPathComponent(), withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        let tmp = URL(fileURLWithPath: arquivo.path + ".tmp")
        do {
            try dados.write(to: tmp)
            try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: tmp.path)
            if rename(tmp.path, arquivo.path) != 0 { try? fm.removeItem(at: tmp) }
        } catch {
            try? fm.removeItem(at: tmp)
        }
    }
}
