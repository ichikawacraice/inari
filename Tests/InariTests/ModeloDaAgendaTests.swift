import Foundation
import InariNucleo
import Testing
@testable import Inari

private final class ContaChamadas: EnviaMensagem, CriaSessao, @unchecked Sendable {
    private let trava = NSLock()
    private var _chamadas = 0
    var chamadas: Int { trava.withLock { _chamadas } }
    func enviar(_ texto: String, para sessaoDoApp: String) async -> ResultadoDoEnvio {
        trava.withLock { _chamadas += 1 }
        return .enviou
    }
    func criar(_ texto: String, naPasta pasta: String) async -> ResultadoDoEnvio {
        trava.withLock { _chamadas += 1 }
        return .enviou
    }
}

private final class OrcaFalso: EnviaAoOrca, @unchecked Sendable {
    private let trava = NSLock()
    private var _feitos: [String] = []
    var feitos: [String] { trava.withLock { _feitos } }
    func enviar(_ texto: String, sessao: String) async -> ResultadoDoEnvio {
        trava.withLock { _feitos.append("send \(sessao) \(texto)") }
        return .enviou
    }
    func lancar(_ texto: String, worktree: String, agente: String) async -> ResultadoDoEnvio {
        trava.withLock { _feitos.append("launch \(agente) \(worktree) \(texto)") }
        return .enviou
    }
}

private struct ErroDeDisco: Error {}

@MainActor
struct ModeloDaAgendaTests {
    private let idValido = "local_12345678-1234-1234-1234-123456789abc"

    private func arquivoTemporario() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("inari-agenda-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent("agenda.json")
    }

    private func pedidoVencido(em agora: Date, atraso: TimeInterval = 10) -> PedidoAgendado {
        PedidoAgendado(
            texto: "faça isso", destino: .sessao(sessaoDoApp: idValido, titulo: "Minha sessão"),
            quando: .hora(agora.addingTimeInterval(-atraso)), criadoEm: agora.addingTimeInterval(-atraso - 3600))
    }

    @Test func agendaNaoEnviaQuandoFalhaGravarEmEnvio() async throws {
        let arquivo = arquivoTemporario()
        try FileManager.default.createDirectory(
            at: arquivo.deletingLastPathComponent(), withIntermediateDirectories: true)
        let agora = Date()
        try Agenda(pedidos: [pedidoVencido(em: agora)]).codificar().write(to: arquivo)

        let conta = ContaChamadas()
        let modelo = ModeloDaAgenda(
            enviador: conta, criador: conta, arquivo: arquivo, gravador: { _, _ in throw ErroDeDisco() })
        modelo.carregar()
        modelo.passo(agora: agora)
        for _ in 0..<10 { await Task.yield() }

        #expect(conta.chamadas == 0)
        #expect(modelo.pedidos.count == 1)
        let noDisco = try #require(Agenda.decodificar(Data(contentsOf: arquivo)))
        #expect(noDisco.pedidos.count == 1)
        #expect(noDisco.emEnvio.isEmpty)
    }

    @Test func perdidoViraAvisoMesmoSemDisco() async throws {
        let arquivo = arquivoTemporario()
        try FileManager.default.createDirectory(
            at: arquivo.deletingLastPathComponent(), withIntermediateDirectories: true)
        let agora = Date()
        try Agenda(pedidos: [pedidoVencido(em: agora, atraso: 13 * 3600)]).codificar().write(to: arquivo)

        let conta = ContaChamadas()
        let modelo = ModeloDaAgenda(
            enviador: conta, criador: conta, arquivo: arquivo, gravador: { _, _ in throw ErroDeDisco() })
        modelo.carregar()
        modelo.passo(agora: agora)
        for _ in 0..<10 { await Task.yield() }

        #expect(conta.chamadas == 0)
        #expect(modelo.avisos.count == 1)
        #expect(modelo.pedidos.isEmpty)
    }

    @Test func agendarSemDiscoRecusa() {
        let conta = ContaChamadas()
        let modelo = ModeloDaAgenda(
            enviador: conta, criador: conta, arquivo: arquivoTemporario(), gravador: { _, _ in throw ErroDeDisco() })
        let r = modelo.agendar(
            texto: "oi", destino: .sessao(sessaoDoApp: idValido, titulo: "S"),
            quando: .hora(Date().addingTimeInterval(3600)))
        #expect(r == .semDisco)
        #expect(modelo.pedidos.isEmpty)
    }

    @Test func pedidoDoOrcaSaiPeloOrcaENãoPeloAppDoClaude() async throws {
        let arquivo = arquivoTemporario()
        try FileManager.default.createDirectory(at: arquivo.deletingLastPathComponent(), withIntermediateDirectories: true)
        let agora = Date()
        let antes = agora.addingTimeInterval(-10)
        try Agenda(pedidos: [
            PedidoAgendado(texto: "a", destino: .orca(sessao: "abc-1", titulo: "Chat"), quando: .hora(antes), criadoEm: antes),
            PedidoAgendado(
                texto: "b", destino: .novaNoOrca(worktree: "r::/p", nome: "p", agente: "codex"), quando: .hora(antes),
                criadoEm: antes),
        ]).codificar().write(to: arquivo)
        let conta = ContaChamadas()
        let orca = OrcaFalso()
        let modelo = ModeloDaAgenda(enviador: conta, criador: conta, orca: orca, arquivo: arquivo)
        modelo.carregar()
        modelo.passo(agora: agora)
        for _ in 0..<50 where orca.feitos.count < 2 { await Task.yield() }

        #expect(conta.chamadas == 0)
        #expect(Set(orca.feitos) == ["send abc-1 a", "launch codex r::/p b"])
    }
}
