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

        let (avisos, continuacao) = AsyncStream<Void>.makeStream()
        let vigia = VigiaRecursiva(
            pasta: raiz, fila: DispatchQueue(label: "teste.vigia.rec"),
            filtro: { $0.contains("/perguntas/") }
        ) { continuacao.yield() }
        #expect(vigia.iniciar())
        defer { vigia.parar() }

        // A subpasta nasce depois do `iniciar()`: o FSEvents entrega eventos feitos pouco antes do início
        // (medido na INA-F66), e uma pasta criada antes faria o aviso chegar sem provar nada.
        try FileManager.default.createDirectory(at: projeto, withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: projeto.appending(path: "Q1.json"))

        let chegou: Void? = await primeiro(de: avisos)
        continuacao.finish()
        #expect(chegou != nil)
    }

    /// Só avisa por caminho que passa no filtro (caminho absoluto, com barras).
    /// `perguntas/` só nasce depois que o vigia já viu `outra/coisa.json` e a fila dele esvaziou: um aviso
    /// vindo de `outra/` (ou dos eventos de antes do início, que o FSEvents também entrega — INA-F66)
    /// chega antes de `perguntas/` existir e lê `false`. Espera só por evento, nunca por relógio.
    @Test func filtroBarra() async throws {
        let raiz = try pastaTemporaria()
        defer { try? FileManager.default.removeItem(at: raiz) }
        let fm = FileManager.default
        try fm.createDirectory(at: raiz.appending(path: "outra"), withIntermediateDirectories: true)
        let perguntas = raiz.appending(path: "perguntas", directoryHint: .isDirectory)

        let (avisos, continuacao) = AsyncStream<Bool>.makeStream()
        let (cerca, abrirCerca) = AsyncStream<Void>.makeStream()
        let fila = DispatchQueue(label: "teste.vigia.filtro")
        let vigia = VigiaRecursiva(
            pasta: raiz, fila: fila,
            filtro: { caminho in
                if caminho.hasSuffix("/outra/coisa.json") { abrirCerca.yield() }
                return caminho.contains("/perguntas/")
            }
        ) { continuacao.yield(FileManager.default.fileExists(atPath: perguntas.path)) }
        #expect(vigia.iniciar())
        defer { vigia.parar() }

        try Data("{}".utf8).write(to: raiz.appending(path: "outra/coisa.json"))
        let viuOutra: Void? = await primeiro(de: cerca)
        abrirCerca.finish()
        #expect(viuOutra != nil)
        fila.sync {}  // o lote de `outra/coisa.json` já terminou, com ou sem aviso.

        try fm.createDirectory(at: perguntas.appending(path: "x"), withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: perguntas.appending(path: "x/Q1.json"))

        let perguntasJaExistia = await primeiro(de: avisos)
        continuacao.finish()
        #expect(perguntasJaExistia == true)
    }

    @Test func pastaAusente() {
        let pasta = FileManager.default.temporaryDirectory
            .appending(path: "vigia-rec-ausente-\(UUID().uuidString)", directoryHint: .isDirectory)
        let vigia = VigiaRecursiva(pasta: pasta, fila: DispatchQueue(label: "teste.vigia.ausente")) {}
        #expect(vigia.iniciar() == false)
        #expect(!FileManager.default.fileExists(atPath: pasta.path))
    }
}
