import Foundation
import InariNucleo
import Testing
@testable import Inari

@MainActor
struct ModeloDePerguntasTests {
    private func pastaComUmaPergunta() throws -> (PastaDePerguntas, URL) {
        let raiz = FileManager.default.temporaryDirectory.appending(path: "inari-perguntas-\(UUID().uuidString)")
        let projeto = raiz.appending(path: "perguntas/teste")
        try FileManager.default.createDirectory(at: projeto, withIntermediateDirectories: true)
        let json = #"{"id": "Q1", "titulo": "Prova", "caso": "Caso.", "estado": "aberta", "criadoEm": "2026-12-06T01:00:00.000Z"}"#
        try Data(json.utf8).write(to: projeto.appending(path: "Q1.json"))
        return (PastaDePerguntas(raiz: raiz), projeto)
    }

    /// Espera a primeira leitura pôr a pergunta na lista (evento, com prazo) e passa a trava de clique.
    private func carregado(_ pasta: PastaDePerguntas) async throws -> (ModeloDePerguntas, PerguntaDoKit) {
        let modelo = ModeloDePerguntas(pasta: pasta)
        modelo.iniciar()
        for _ in 0..<200 where modelo.grupos.isEmpty { try await Task.sleep(for: .milliseconds(10)) }
        let p = try #require(modelo.grupos.first?.perguntas.first)
        // A trava de clique conta da última mudança da lista: o teste é o tempo, não um palpite.
        try await Task.sleep(for: .seconds(travaDeClique))
        return (modelo, p)
    }

    @Test func respondidaSaiDaListaNaHora() async throws {
        let (pasta, _) = try pastaComUmaPergunta()
        let (modelo, p) = try await carregado(pasta)
        defer { modelo.parar() }
        modelo.responder(p, com: "sim")
        #expect(modelo.grupos.isEmpty)
        #expect(modelo.abertas == 0)
        #expect(modelo.erro == nil)
        #expect(pasta.abertas().isEmpty)
    }

    @Test func dispensadaSaiDaListaNaHora() async throws {
        let (pasta, _) = try pastaComUmaPergunta()
        let (modelo, p) = try await carregado(pasta)
        defer { modelo.parar() }
        modelo.dispensar(p)
        #expect(modelo.grupos.isEmpty)
    }

    @Test func envioQueFalhaDeixaAPerguntaComAviso() async throws {
        let (pasta, projeto) = try pastaComUmaPergunta()
        let (modelo, p) = try await carregado(pasta)
        defer {
            modelo.parar()
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: projeto.path)
        }
        // Pasta sem escrita: o arquivo temporário não nasce e a gravação falha.
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: projeto.path)
        modelo.responder(p, com: "sim")
        #expect(modelo.grupos.first?.perguntas.map(\.id) == [p.id])
        #expect(modelo.erro != nil)
    }
}
