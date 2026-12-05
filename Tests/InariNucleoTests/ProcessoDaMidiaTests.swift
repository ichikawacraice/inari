import Foundation
import Testing
@testable import InariNucleo

@Suite struct ProcessoDaMidiaTests {
    private struct PrazoEstourado: Error {}

    /// `libInariMidia.dylib` ao lado do bundle de teste; sem bundle (executor do Swift Testing), em `.build/debug/`.
    private func dylib(arquivo: String = #filePath) throws -> URL {
        var pastas: [URL] = []
        if let bundle = Bundle.allBundles.first(where: { $0.bundleURL.pathExtension == "xctest" }) {
            pastas.append(bundle.bundleURL.deletingLastPathComponent())
        }
        let raiz = URL(fileURLWithPath: arquivo).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        pastas.append(raiz.appendingPathComponent(".build/debug"))
        let urls = pastas.map { $0.appendingPathComponent("libInariMidia.dylib") }
        let achada = urls.first { FileManager.default.fileExists(atPath: $0.path) }
        return try #require(achada, "Falta libInariMidia.dylib em \(urls.map(\.path)): rode `swift build --product InariMidia`.")
    }

    private func comPrazo<T: Sendable>(_ segundos: Double, _ trabalho: @escaping @Sendable () async -> T) async throws -> T {
        try await withThrowingTaskGroup(of: T.self) { grupo in
            grupo.addTask { await trabalho() }
            grupo.addTask {
                try await Task.sleep(for: .seconds(segundos))
                throw PrazoEstourado()
            }
            defer { grupo.cancelAll() }
            return try await grupo.next()!
        }
    }

    @Test func primeiraLinhaChegaSemMusica() async throws {
        let processo = ProcessoDaMidia(dylib: try dylib())
        defer { processo.parar() }
        let recebeu = try await comPrazo(10) {
            var it = processo.faixas().makeAsyncIterator()
            return await it.next() != nil
        }
        #expect(recebeu)
    }

    @Test func pararEncerraOStream() async throws {
        let processo = ProcessoDaMidia(dylib: try dylib())
        let stream = processo.faixas()
        let pid = try await comPrazo(10) { () -> Int32? in
            var it = stream.makeAsyncIterator()
            _ = await it.next()
            return processo.pidAtual
        }
        let pidVivo = try #require(pid)
        processo.parar()
        let terminou = try await comPrazo(5) {
            for await _ in stream {}
            return true
        }
        #expect(terminou)
        var morto = false
        for _ in 0..<50 {
            if kill(pidVivo, 0) != 0 { morto = true; break }
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(morto)
    }

    /// Perl vivo que para de escrever (travou): passado o prazo sem linha, o stream manda `nil` e o perl morre.
    @Test func leitorMudoSoltaAFaixa() async throws {
        let codigo = #"$| = 1; print "{\"titulo\":\"A\",\"tocando\":true}\n"; sleep 100;"#
        let processo = ProcessoDaMidia(dylib: URL(fileURLWithPath: "/dev/null"), codigo: codigo, prazoSemLinha: 1)
        defer { processo.parar() }
        let leituras = try await comPrazo(10) { () -> [String?] in
            var it = processo.faixas().makeAsyncIterator()
            let primeira = await it.next()
            let segunda = await it.next()
            return [primeira??.titulo, segunda??.titulo]
        }
        #expect(leituras == ["A", nil])
    }

    @Test func scriptCarregaOSimbolo() {
        #expect(ScriptDaMidia.codigo.contains("inari_midia_rodar"))
    }
}
