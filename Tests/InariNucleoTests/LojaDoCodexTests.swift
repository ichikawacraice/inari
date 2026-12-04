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

    @Test func trocarSemAuthNaCasa() throws {
        let c = try Cenario(); defer { c.limpar() }
        try c.guardarDireto(Self.contaB)
        #expect(try c.loja.trocar(para: Self.contaB, agora: Date()) == false)
        #expect(try Data(contentsOf: c.authDaCasa) == Self.auth(Self.contaB))
    }

    @Test func atualizarGuardadoRecusaAEmUsoEADeOutraConta() throws {
        let c = try Cenario(); defer { c.limpar() }
        try c.guardarDireto(Self.contaA)
        try c.guardarDireto(Self.contaB)
        try c.gravarNaCasa(Self.auth(Self.contaA))
        #expect(throws: ErroDoCodex.contaDesconhecida) { try c.loja.atualizarGuardado(Self.contaA, dados: Self.auth(Self.contaA)) }
        #expect(throws: ErroDoCodex.formato) { try c.loja.atualizarGuardado(Self.contaB, dados: Self.auth(Self.contaA)) }
        let novo = AutenticacaoDoCodexTests.auth(conta: Self.contaB, extra: #""x":1,"#)
        try c.loja.atualizarGuardado(Self.contaB, dados: novo)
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
}
