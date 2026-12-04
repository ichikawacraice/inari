import Foundation
import Testing
@testable import InariNucleo

@Suite struct VigiaRecursivaTests {
    private func pastaTemporaria() throws -> URL {
        let pasta = FileManager.default.temporaryDirectory
            .appending(path: "vigia-rec-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
        return pasta
    }

    /// Espera o primeiro valor do fluxo, com prazo de 5 s.
    private func primeiro<T: Sendable>(de fluxo: AsyncStream<T>) async -> T? {
        await withTaskGroup(of: T?.self) { grupo in
            grupo.addTask {
                for await valor in fluxo { return valor }
                return nil
            }
            grupo.addTask {
                try? await Task.sleep(for: .seconds(5))
                return nil
            }
            let resultado = await grupo.next() ?? nil
            grupo.cancelAll()
            return resultado
        }
    }

    @Test func avisaEmSubpasta() async throws {
        let raiz = try pastaTemporaria()
        defer { try? FileManager.default.removeItem(at: raiz) }
        let projeto = raiz.appending(path: "perguntas/inari", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: projeto, withIntermediateDirectories: true)

        let (avisos, continuacao) = AsyncStream<Void>.makeStream()
        let vigia = VigiaRecursiva(
            pasta: raiz, fila: DispatchQueue(label: "teste.vigia.rec"),
            filtro: { $0.contains("/perguntas/") }
        ) { continuacao.yield() }
        #expect(vigia.iniciar())
        defer { vigia.parar() }

        try Data("{}".utf8).write(to: projeto.appending(path: "Q1.json"))

        let chegou: Void? = await primeiro(de: avisos)
        continuacao.finish()
        #expect(chegou != nil)
    }

    @Test func filtroBarra() async throws {
        let raiz = try pastaTemporaria()
        defer { try? FileManager.default.removeItem(at: raiz) }
        let fm = FileManager.default
        try fm.createDirectory(at: raiz.appending(path: "outra"), withIntermediateDirectories: true)
        try fm.createDirectory(at: raiz.appending(path: "perguntas/x"), withIntermediateDirectories: true)
        let segundo = raiz.appending(path: "perguntas/x/Q1.json")

        let (avisos, continuacao) = AsyncStream<Bool>.makeStream()
        let vigia = VigiaRecursiva(
            pasta: raiz, fila: DispatchQueue(label: "teste.vigia.filtro"),
            filtro: { $0.contains("/perguntas/") }
        ) { continuacao.yield(FileManager.default.fileExists(atPath: segundo.path)) }
        #expect(vigia.iniciar())
        defer { vigia.parar() }

        try Data("{}".utf8).write(to: raiz.appending(path: "outra/coisa.json"))
        try Data("{}".utf8).write(to: segundo)

        let segundoJaExistia = await primeiro(de: avisos)
        continuacao.finish()
        #expect(segundoJaExistia == true)
    }

    @Test func pastaAusente() {
        let pasta = FileManager.default.temporaryDirectory
            .appending(path: "vigia-rec-ausente-\(UUID().uuidString)", directoryHint: .isDirectory)
        let vigia = VigiaRecursiva(pasta: pasta, fila: DispatchQueue(label: "teste.vigia.ausente")) {}
        #expect(vigia.iniciar() == false)
        #expect(!FileManager.default.fileExists(atPath: pasta.path))
    }
}
