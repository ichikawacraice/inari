import Foundation
import Testing
@testable import InariNucleo

@Suite struct EntradaNoCodexTests {
    static let conta = "cccc3333-0000-0000-0000-000000000003"

    struct Cenario {
        let base: URL
        let casa: URL
        let temporaria: URL
        let loja: LojaDoCodex
        let codex: URL

        init(script: String) throws {
            base = FileManager.default.temporaryDirectory.appending(path: "inari-entrada-\(UUID().uuidString)")
            casa = base.appending(path: "casa")
            temporaria = base.appending(path: "tmp")
            let bin = base.appending(path: "bin")
            try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: temporaria, withIntermediateDirectories: true)
            try AutenticacaoDoCodexTests.auth(conta: EntradaNoCodexTests.conta).write(to: base.appending(path: "modelo.json"))
            codex = bin.appending(path: "codex")
            try script.replacingOccurrences(of: "@MODELO@", with: base.appending(path: "modelo.json").path)
                .write(to: codex, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: codex.path)
            loja = LojaDoCodex(raiz: base.appending(path: "inari"), casaDoCodex: casa)
        }

        var entrada: EntradaNoCodex { EntradaNoCodex(loja: loja, codex: codex, pastaTemporaria: temporaria) }
        var sobrasNaTemporaria: [String] {
            (try? FileManager.default.contentsOfDirectory(atPath: temporaria.path)) ?? []
        }
        func limpar() { try? FileManager.default.removeItem(at: base) }
    }

    final class Fases: @unchecked Sendable {
        private let trava = NSLock()
        private var lista: [FaseDaEntradaNoCodex] = []
        func add(_ f: FaseDaEntradaNoCodex) { trava.lock(); lista.append(f); trava.unlock() }
        var todas: [FaseDaEntradaNoCodex] { trava.lock(); defer { trava.unlock() }; return lista }
    }

    @Test func acharCodexPrefereOPathEDepoisONvmMaisNovo() throws {
        let base = FileManager.default.temporaryDirectory.appending(path: "inari-achar-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: base) }
        func criar(_ rel: String) throws -> URL {
            let url = base.appending(path: rel)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try "#!/bin/sh\n".write(to: url, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
            return url
        }
        _ = try criar(".nvm/versions/node/v20.1.0/bin/codex")
        let novo = try criar(".nvm/versions/node/v24.3.0/bin/codex")
        let vazio = base.appending(path: "vazio")
        try FileManager.default.createDirectory(at: vazio, withIntermediateDirectories: true)
        let achado = acharCodex(casa: base, path: vazio.path)
        // O ambiente real pode ter codex em /opt/homebrew etc., mas o nvm vem antes deles.
        #expect(achado?.standardizedFileURL.path == novo.standardizedFileURL.path)

        let noPath = try criar("pathbin/codex")
        let viaPath = acharCodex(casa: base, path: "\(vazio.path):\(noPath.deletingLastPathComponent().path)")
        #expect(viaPath?.standardizedFileURL.path == noPath.standardizedFileURL.path)
    }

    @Test func contaSoOUltimoComponenteCodex() {
        #expect(contarProcessosDoCodex("/x/MacOS/codex\n/usr/bin/codexx\ncodex\n/a/Codex (Aperitif)\n") == 2)
    }

    @Test func entraEImportaALoginNova() async throws {
        let c = try Cenario(script: """
            #!/bin/sh
            echo "Abra https://auth.openai.com/oauth/authorize?x=1 para entrar" >&2
            cp "@MODELO@" "$CODEX_HOME/auth.json"
            exit 0
            """)
        defer { c.limpar() }
        let fases = Fases()
        let r = try await c.entrada.entrar(cancelado: { false }, fase: { fases.add($0) })
        #expect(r.id == Self.conta)
        #expect(!r.jaExistia)
        let enderecos = fases.todas.compactMap { fase -> URL? in
            if case let .esperando(_, e) = fase { return e } else { return nil }
        }
        #expect(enderecos.contains(URL(string: "https://auth.openai.com/oauth/authorize?x=1")!))
        #expect(c.sobrasNaTemporaria.isEmpty)
    }

    @Test func statusDeErroViraNaoEntrou() async throws {
        let c = try Cenario(script: "#!/bin/sh\nexit 1\n")
        defer { c.limpar() }
        await #expect(throws: ErroDoCodex.naoEntrou) {
            try await c.entrada.entrar(cancelado: { false }, fase: { _ in })
        }
        #expect(c.sobrasNaTemporaria.isEmpty)
    }

    @Test func prazoMataOProcesso() async throws {
        let c = try Cenario(script: "#!/bin/sh\nexec sleep 30\n")
        defer { c.limpar() }
        let inicio = Date()
        await #expect(throws: ErroDoCodex.prazo(minutos: 0)) {
            try await c.entrada.entrar(prazo: .seconds(1), cancelado: { false }, fase: { _ in })
        }
        #expect(Date().timeIntervalSince(inicio) < 10)
        #expect(c.sobrasNaTemporaria.isEmpty)
    }

    @Test func cancelarMataOProcesso() async throws {
        let c = try Cenario(script: "#!/bin/sh\nexec sleep 30\n")
        defer { c.limpar() }
        await #expect(throws: ErroDoCodex.cancelado) {
            try await c.entrada.entrar(cancelado: { true }, fase: { _ in })
        }
        #expect(c.sobrasNaTemporaria.isEmpty)
    }

    @Test func semCodexQuandoNaoInicia() async throws {
        let c = try Cenario(script: "#!/bin/sh\n")
        defer { c.limpar() }
        let inexistente = EntradaNoCodex(loja: c.loja, codex: c.base.appending(path: "nao-existe"), pastaTemporaria: c.temporaria)
        await #expect(throws: ErroDoCodex.semCodex) {
            try await inexistente.entrar(cancelado: { false }, fase: { _ in })
        }
        #expect(c.sobrasNaTemporaria.isEmpty)
    }
}
