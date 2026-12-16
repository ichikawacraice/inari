import Foundation
import Testing
@testable import InariNucleo

@Suite struct LojaDoCodexTests {
    static let contaA = "aaaa1111-0000-0000-0000-000000000001"
    static let contaB = "bbbb2222-0000-0000-0000-000000000002"

    struct Cenario {
        let base: URL
        let raiz: URL
        let casa: URL
        let loja: LojaDoCodex
        var authDaCasa: URL { casa.appending(path: "auth.json") }

        init() throws {
            base = FileManager.default.temporaryDirectory.appending(path: "inari-codex-\(UUID().uuidString)")
            raiz = base.appending(path: "inari")
            casa = base.appending(path: "codex")
            try FileManager.default.createDirectory(at: casa, withIntermediateDirectories: true)
            loja = LojaDoCodex(raiz: raiz, casaDoCodex: casa)
        }

        func gravarNaCasa(_ dados: Data) throws { try dados.write(to: authDaCasa) }
        func guardado(_ id: String) -> URL { raiz.appending(path: "contas/\(id)/auth.json") }
        func permissao(_ url: URL) throws -> Int {
            (try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int) ?? -1
        }
        /// Guarda a conta como o app guarda: importa um auth.json falso (arquivo + estado.json).
        func guardarDireto(_ id: String) throws {
            let fonte = base.appending(path: "fonte-\(id).json")
            try AutenticacaoDoCodexTests.auth(conta: id).write(to: fonte)
            _ = try loja.importar(fonte, agora: Date())
        }
        func limpar() { try? FileManager.default.removeItem(at: base) }
    }

    static func auth(_ conta: String) -> Data { AutenticacaoDoCodexTests.auth(conta: conta) }

    @Test func listaAEmUsoEAsGuardadas() throws {
        let c = try Cenario(); defer { c.limpar() }
        try c.guardarDireto(Self.contaB)
        try c.gravarNaCasa(Self.auth(Self.contaA))
        let lista = c.loja.contas()
        #expect(lista.count == 2)
        #expect(lista.allSatisfy { $0.produto == .codex })
        let a = try #require(lista.first { $0.id == Self.contaA })
        let b = try #require(lista.first { $0.id == Self.contaB })
        #expect(a.ativa && !a.salva)
        #expect(!b.ativa && b.salva)
        #expect(a.nome == "a@b.co")
        #expect(c.loja.idEmUso() == Self.contaA)
    }

    @Test func guardarEmUsoCria0600ERegistra() throws {
        let c = try Cenario(); defer { c.limpar() }
        try c.gravarNaCasa(Self.auth(Self.contaA))
        let id = try c.loja.guardarEmUso(agora: Date(timeIntervalSince1970: 1_800_000_000))
        #expect(id == Self.contaA)
        #expect(try c.permissao(c.guardado(id)) == 0o600)
        #expect(try c.permissao(c.guardado(id).deletingLastPathComponent()) == 0o700)
        #expect(try Data(contentsOf: c.guardado(id)) == Self.auth(Self.contaA))
        let estado = try String(contentsOf: c.raiz.appending(path: "estado.json"), encoding: .utf8)
        #expect(estado.contains(Self.contaA))
        #expect(estado.contains("salvoEm"))
        #expect(c.loja.contas().first { $0.id == Self.contaA }?.salva == true)
    }

    @Test func guardarEmUsoSemLoginEFormato() throws {
        let c = try Cenario(); defer { c.limpar() }
        #expect(throws: ErroDoCodex.semLogin) { try c.loja.guardarEmUso(agora: Date()) }
        try c.gravarNaCasa(Data("lixo".utf8))
        #expect(throws: ErroDoCodex.formato) { try c.loja.guardarEmUso(agora: Date()) }
    }

    @Test func trocarGuardaADeAntesEPoeANova() throws {
        let c = try Cenario(); defer { c.limpar() }
        try c.guardarDireto(Self.contaB)
        let antes = Self.auth(Self.contaA)
        try c.gravarNaCasa(antes)
        let jaEstava = try c.loja.trocar(para: Self.contaB, agora: Date())
        #expect(jaEstava == false)
        #expect(try Data(contentsOf: c.authDaCasa) == Self.auth(Self.contaB))
        #expect(try Data(contentsOf: c.guardado(Self.contaA)) == antes)
        #expect(try c.permissao(c.authDaCasa) == 0o600)
        #expect(c.loja.idEmUso() == Self.contaB)
    }

    @Test func trocarParaAEmUso() throws {
        let c = try Cenario(); defer { c.limpar() }
        try c.guardarDireto(Self.contaA)
        try c.gravarNaCasa(Self.auth(Self.contaA))
        #expect(try c.loja.trocar(para: Self.contaA, agora: Date()) == true)
        #expect(try Data(contentsOf: c.authDaCasa) == Self.auth(Self.contaA))
    }

    @Test func trocarComAuthTortoRecusa() throws {
        let c = try Cenario(); defer { c.limpar() }
        try c.guardarDireto(Self.contaB)
        let torto = Data("{torto".utf8)
        try c.gravarNaCasa(torto)
        #expect(throws: ErroDoCodex.formato) { try c.loja.trocar(para: Self.contaB, agora: Date()) }
        #expect(try Data(contentsOf: c.authDaCasa) == torto)
    }

    @Test func trocarParaContaDesconhecida() throws {
        let c = try Cenario(); defer { c.limpar() }
        try c.gravarNaCasa(Self.auth(Self.contaA))
        #expect(throws: ErroDoCodex.contaDesconhecida) { try c.loja.trocar(para: Self.contaB, agora: Date()) }
        #expect(throws: ErroDoCodex.contaDesconhecida) { try c.loja.trocar(para: "../x", agora: Date()) }
    }

    @Test func trocarEmModoChaveiro() throws {
        let c = try Cenario(); defer { c.limpar() }
        try c.guardarDireto(Self.contaB)
        try c.gravarNaCasa(Self.auth(Self.contaA))
        let config = c.casa.appending(path: "config.toml")
        try Data("model = \"x\"\ncli_auth_credentials_store = \"keyring\"\n".utf8).write(to: config)
        #expect(c.loja.emModoChaveiro())
        #expect(throws: ErroDoCodex.modoChaveiro) { try c.loja.trocar(para: Self.contaB, agora: Date()) }
        #expect(try Data(contentsOf: c.authDaCasa) == Self.auth(Self.contaA))

        try Data("  # cli_auth_credentials_store = \"keyring\"\n".utf8).write(to: config)
        #expect(!c.loja.emModoChaveiro())
        #expect(try c.loja.trocar(para: Self.contaB, agora: Date()) == false)
        #expect(try Data(contentsOf: c.authDaCasa) == Self.auth(Self.contaB))
    }

    @Test func trocarSemAuthNaCasaRecusaENaoGrava() throws {
        let c = try Cenario(); defer { c.limpar() }
        try c.guardarDireto(Self.contaB)
        #expect(throws: ErroDoCodex.semLogin) { try c.loja.trocar(para: Self.contaB, agora: Date()) }
        #expect(!FileManager.default.fileExists(atPath: c.authDaCasa.path))
    }

    @Test func trocarNaoApagaODestinoQuandoOGuardadoSumiu() throws {
        let c = try Cenario(); defer { c.limpar() }
        try c.guardarDireto(Self.contaB)
        try c.gravarNaCasa(Self.auth(Self.contaA))
        try FileManager.default.removeItem(at: c.guardado(Self.contaB))
        #expect(throws: ErroDoCodex.contaDesconhecida) { try c.loja.trocar(para: Self.contaB, agora: Date()) }
        #expect(try Data(contentsOf: c.authDaCasa) == Self.auth(Self.contaA))
    }

    @Test(arguments: [
        ("cli_auth_credentials_store = \"file\" # não keyring\n", false),
        ("cli_auth_credentials_store = 'file'\n", false),
        ("  cli_auth_credentials_store=\"file\"\n", false),
        ("cli_auth_credentials_store = \"auto\"\n", true),
        ("cli_auth_credentials_store = \"keyring\"\n", true),
        ("cli_auth_credentials_store = 'keyring' # x\n", true),
        ("# cli_auth_credentials_store = \"keyring\"\n", false),
        ("model = \"x\"\n[profiles.x]\ncli_auth_credentials_store = \"keyring\"\n", false),
        ("cli_auth_credentials_store = \"keyring\"\n[profiles.x]\nmodel = \"x\"\n", true),
        ("model = \"keyring\"\n", false),
    ] as [(String, Bool)])
    func modoDeCredencialDoConfig(texto: String, chaveiro: Bool) throws {
        let c = try Cenario(); defer { c.limpar() }
        #expect(!c.loja.emModoChaveiro())
        try Data(texto.utf8).write(to: c.casa.appending(path: "config.toml"))
        #expect(c.loja.emModoChaveiro() == chaveiro)
    }

    @Test func renovarGuardadoRecusaAEmUsoEFormatoETrocaSoComResposta() async throws {
        let c = try Cenario(); defer { c.limpar() }
        try c.guardarDireto(Self.contaA)
        try c.guardarDireto(Self.contaB)
        try c.gravarNaCasa(Self.auth(Self.contaA))
        let chamou = CaixaDoTeste<Bool>()
        await #expect(throws: ErroDoCodex.contaDesconhecida) {
            _ = try await c.loja.renovarGuardado(Self.contaA) { _, _ in chamou.valor = true; return nil }
        }
        #expect(chamou.valor == nil)
        await #expect(throws: ErroDoCodex.formato) {
            _ = try await c.loja.renovarGuardado(Self.contaB) { _, _ in Self.auth(Self.contaA) }
        }
        let antes = try Data(contentsOf: c.guardado(Self.contaB))
        let semResposta = try await c.loja.renovarGuardado(Self.contaB) { login, dados in
            #expect(login.conta == Self.contaB)
            #expect(dados == antes)
            return nil
        }
        #expect(semResposta == nil)
        #expect(try Data(contentsOf: c.guardado(Self.contaB)) == antes)
        let novo = AutenticacaoDoCodexTests.auth(conta: Self.contaB, extra: #""x":1,"#)
        let login = try await c.loja.renovarGuardado(Self.contaB) { _, _ in novo }
        #expect(login?.conta == Self.contaB)
        #expect(try Data(contentsOf: c.guardado(Self.contaB)) == novo)
        #expect(try c.permissao(c.guardado(Self.contaB)) == 0o600)
    }

    @Test func importarConfereEGuarda() throws {
        let c = try Cenario(); defer { c.limpar() }
        let fonte = c.base.appending(path: "fora.json")
        try Self.auth(Self.contaB).write(to: fonte)
        let r1 = try c.loja.importar(fonte, agora: Date())
        #expect(r1.id == Self.contaB && r1.jaExistia == false)
        let r2 = try c.loja.importar(fonte, agora: Date())
        #expect(r2.jaExistia == true)
        try Data("lixo".utf8).write(to: fonte)
        #expect(throws: ErroDoCodex.formato) { try c.loja.importar(fonte, agora: Date()) }
    }

    @Test func nomearRepetidoEntreContasDoCodex() throws {
        let c = try Cenario(); defer { c.limpar() }
        try c.guardarDireto(Self.contaA)
        try c.guardarDireto(Self.contaB)
        #expect(try c.loja.nomear(Self.contaA, nome: "  Trabalho ") == "Trabalho")
        #expect(throws: ErroDeNome.repetido) { try c.loja.nomear(Self.contaB, nome: "trabalho") }
        #expect(throws: ErroDeNome.vazio) { try c.loja.nomear(Self.contaB, nome: "  ") }
        #expect(throws: ErroDeNome.contaDesconhecida) { try c.loja.nomear("zzz", nome: "x") }
        #expect(c.loja.contas().first { $0.id == Self.contaA }?.nome == "Trabalho")
    }

    @Test func removerTiraDaListaEGuardaOAuth() throws {
        let c = try Cenario(); defer { c.limpar() }
        try c.guardarDireto(Self.contaB)
        try c.gravarNaCasa(Self.auth(Self.contaA))
        #expect(throws: ErroDeNome.emUso) { try c.loja.remover(Self.contaA) }
        try c.loja.remover(Self.contaB, agora: Date(timeIntervalSince1970: 1_800_000_000))
        #expect(c.loja.contas().map(\.id) == [Self.contaA])
        #expect(FileManager.default.fileExists(
            atPath: c.raiz.appending(path: "removidas/\(Self.contaB)-1800000000/auth.json").path))
    }
}
