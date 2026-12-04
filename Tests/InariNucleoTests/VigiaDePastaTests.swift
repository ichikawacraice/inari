import Foundation
import Testing
@testable import InariNucleo

@Suite struct VigiaDePastaTests {
    @Test func avisaQuandoArquivoChega() async throws {
        let pasta = FileManager.default.temporaryDirectory
            .appending(path: "vigia-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: pasta) }
        let (avisos, continuacao) = AsyncStream<Void>.makeStream()
        let vigia = VigiaDePasta(pasta: pasta, fila: DispatchQueue(label: "teste.vigia")) { continuacao.yield() }
        vigia.iniciar()
        defer { vigia.parar() }

        try Data("{}".utf8).write(to: pasta.appending(path: "a.json"))

        let chegou = await withTaskGroup(of: Bool.self) { grupo in
            grupo.addTask {
                for await _ in avisos { return true }
                return false
            }
            grupo.addTask {
                try? await Task.sleep(for: .seconds(2))
                return false
            }
            let primeiro = await grupo.next() ?? false
            grupo.cancelAll()
            continuacao.finish()
            return primeiro
        }
        #expect(chegou)
    }
}
