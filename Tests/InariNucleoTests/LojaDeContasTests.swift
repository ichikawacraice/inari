import Foundation
import Testing
@testable import InariNucleo

private func pastaTemporaria() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

private func escrever(_ texto: String, em url: URL) throws {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try texto.write(to: url, atomically: true, encoding: .utf8)
}

private func configComTabulacao(_ pares: [(String, JSONOrdenado)]) -> String {
    JSONOrdenado.objeto(pares).texto(recuo: .tabulacao)
}

private func configAtiva(_ uuid: String) -> String {
    configComTabulacao([
        ("tema", .texto("escuro")),
        ("oauth:tokenCacheV2", .texto("x")),
        ("lastKnownAccountUuid", .texto(uuid)),
    ])
}

@Suite struct LojaDeContasTests {
    @Test func configComTabulacaoLeAAtiva() throws {
        let raiz = try pastaTemporaria()
        defer { try? FileManager.default.removeItem(at: raiz) }
        try escrever(configAtiva("abc-123"), em: raiz.appendingPathComponent("config.json"))
        #expect(try PastaDoApp(raiz: raiz).contaAtiva() == "abc-123")
    }

    @Test func semTokenCacheV2NaoHaAtiva() throws {
        let raiz = try pastaTemporaria()
        defer { try? FileManager.default.removeItem(at: raiz) }
        let texto = configComTabulacao([("lastKnownAccountUuid", .texto("abc"))])
        try escrever(texto, em: raiz.appendingPathComponent("config.json"))
        #expect(try PastaDoApp(raiz: raiz).contaAtiva() == nil)
    }

    @Test func configComDoisEspacosEFormato() throws {
        let raiz = try pastaTemporaria()
        defer { try? FileManager.default.removeItem(at: raiz) }
        let texto = JSONOrdenado.objeto([("a", .texto("b"))]).texto(recuo: .espacos(2))
        try escrever(texto, em: raiz.appendingPathComponent("config.json"))
        #expect(throws: ErroDaPasta.formato) { try PastaDoApp(raiz: raiz).contaAtiva() }
    }

    @Test func configAusenteESemConfig() throws {
        let raiz = try pastaTemporaria()
        defer { try? FileManager.default.removeItem(at: raiz) }
        #expect(throws: ErroDaPasta.semConfig) { try PastaDoApp(raiz: raiz).lerConfig() }
    }

    @Test func uuidInseguroEIdInseguro() throws {
        let raiz = try pastaTemporaria()
        defer { try? FileManager.default.removeItem(at: raiz) }
        try escrever(configAtiva("../x"), em: raiz.appendingPathComponent("config.json"))
        #expect(throws: ErroDaPasta.idInseguro) { try PastaDoApp(raiz: raiz).contaAtiva() }
    }

    @Test func cookiesNaRaizSemNetwork() throws {
        let raiz = try pastaTemporaria()
        defer { try? FileManager.default.removeItem(at: raiz) }
        let nomes = PastaDoApp(raiz: raiz).cookies.map { $0.path }
        #expect(nomes == [raiz.appendingPathComponent("Cookies").path, raiz.appendingPathComponent("Cookies-journal").path])
    }

    @Test func cookiesEmNetworkQuandoExiste() throws {
        let raiz = try pastaTemporaria()
        defer { try? FileManager.default.removeItem(at: raiz) }
        try FileManager.default.createDirectory(at: raiz.appendingPathComponent("Network"), withIntermediateDirectories: true)
        let nomes = PastaDoApp(raiz: raiz).cookies.map { $0.path }
        #expect(nomes == [raiz.appendingPathComponent("Network/Cookies").path, raiz.appendingPathComponent("Network/Cookies-journal").path])
    }

    private func loja(ativa: String?, estado: String?) throws -> (LojaDeContas, URL) {
        let base = try pastaTemporaria()
        let app = base.appendingPathComponent("app")
        let dados = base.appendingPathComponent("dados")
        try escrever(ativa.map(configAtiva) ?? configComTabulacao([("tema", .texto("escuro"))]), em: app.appendingPathComponent("config.json"))
        if let estado { try escrever(estado, em: dados.appendingPathComponent("estado.json")) }
        return (LojaDeContas(raiz: dados, app: PastaDoApp(raiz: app)), base)
    }

    @Test func contasListaAsDoEstadoComNomeESalva() throws {
        let estado = #"{"contas":{"aaaaaaaa-1111":{"nome":"Pessoal","salvoEm":"x"},"bbbbbbbb-2222":{"salvoEm":"y"}},"ativa":"aaaaaaaa-1111"}"#
        let (loja, base) = try loja(ativa: "aaaaaaaa-1111", estado: estado)
        defer { try? FileManager.default.removeItem(at: base) }
        try escrever("{}", em: loja.perfil("aaaaaaaa-1111").appendingPathComponent("config.json"))
        let contas = try loja.contas()
        #expect(contas == [
            ContaGuardada(id: "aaaaaaaa-1111", nome: "Pessoal", salva: true, ativa: true),
            ContaGuardada(id: "bbbbbbbb-2222", nome: "bbbbbbbb", salva: false, ativa: false),
        ])
    }

    @Test func ativaForaDoEstadoEntraSemLogin() throws {
        let (loja, base) = try loja(ativa: "cccccccc-3333", estado: #"{"contas":{"aaaaaaaa-1":{"nome":"A"}}}"#)
        defer { try? FileManager.default.removeItem(at: base) }
        let contas = try loja.contas()
        #expect(contas.last == ContaGuardada(id: "cccccccc-3333", nome: "cccccccc", salva: false, ativa: true))
        #expect(contas.count == 2)
    }

    @Test func estadoTortoDaListaVaziaSemErro() throws {
        let (loja, base) = try loja(ativa: nil, estado: "{nao e json")
        defer { try? FileManager.default.removeItem(at: base) }
        #expect(try loja.contas().isEmpty)
    }

    @Test func uuidInseguroNoEstadoEDescartado() throws {
        let (loja, base) = try loja(ativa: nil, estado: #"{"contas":{"../x":{"nome":"ruim"},"ok-1":{"nome":"Boa"}}}"#)
        defer { try? FileManager.default.removeItem(at: base) }
        #expect(try loja.contas().map(\.id) == ["ok-1"])
    }

    // MARK: Dar nome

    private static let estadoDoNome = """
    {
      "contas": {
        "aaaaaaaa-1111": { "nome": "Velho", "salvoEm": "2020-01-01T00:00:00.000Z", "extra": 7 },
        "bbbbbbbb-2222": { "nome": "Conta B" },
        "dddddddd-4444": { "salvoEm": "y" }
      },
      "ativa": "aaaaaaaa-1111",
      "desconhecido": true
    }
    """

    private func estadoLido(_ loja: LojaDeContas) throws -> JSONOrdenado {
        let texto = try String(contentsOf: loja.raiz.appendingPathComponent("estado.json"), encoding: .utf8)
        return try JSONOrdenado.ler(texto)
    }

    @Test func nomearGravaONomeEMantemSalvoEmECampos() throws {
        let (loja, base) = try loja(ativa: "aaaaaaaa-1111", estado: Self.estadoDoNome)
        defer { try? FileManager.default.removeItem(at: base) }
        #expect(try loja.nomear("aaaaaaaa-1111", nome: "  Novo  ") == "Novo")
        let estado = try estadoLido(loja)
        let conta = estado["contas"]?["aaaaaaaa-1111"]
        #expect(conta?["nome"]?.comoTexto == "Novo")
        #expect(conta?["salvoEm"]?.comoTexto == "2020-01-01T00:00:00.000Z")
        #expect(conta?["extra"] == .numero("7"))
        #expect(estado["desconhecido"] == .booleano(true))
        #expect(estado["contas"]?["bbbbbbbb-2222"]?["nome"]?.comoTexto == "Conta B")
        let texto = try String(contentsOf: loja.raiz.appendingPathComponent("estado.json"), encoding: .utf8)
        #expect(texto == estado.texto(recuo: .espacos(2)))
    }

    @Test func nomearContaAtivaForaDoEstadoCriaAEntradaComSalvoEmNulo() throws {
        let (loja, base) = try loja(ativa: "cccccccc-3333", estado: Self.estadoDoNome)
        defer { try? FileManager.default.removeItem(at: base) }
        _ = try loja.nomear("cccccccc-3333", nome: "Nova")
        let conta = try estadoLido(loja)["contas"]?["cccccccc-3333"]
        #expect(conta == .objeto([("nome", .texto("Nova")), ("salvoEm", .nulo)]))
    }

    @Test func nomearRecusaVazioLongoRepetidoEDesconhecida() throws {
        let (loja, base) = try loja(ativa: "aaaaaaaa-1111", estado: Self.estadoDoNome)
        defer { try? FileManager.default.removeItem(at: base) }
        let arquivo = loja.raiz.appendingPathComponent("estado.json")
        let antes = try Data(contentsOf: arquivo)
        let casos: [(String, String, ErroDeNome)] = [
            ("aaaaaaaa-1111", "   ", .vazio),
            ("aaaaaaaa-1111", String(repeating: "x", count: 41), .longo),
            ("aaaaaaaa-1111", "conta b", .repetido),
            ("aaaaaaaa-1111", "DDDDDDDD", .repetido),
            ("ffffffff-9999", "Qualquer", .contaDesconhecida),
        ]
        for (id, nome, erro) in casos {
            #expect(throws: erro) { try loja.nomear(id, nome: nome) }
        }
        #expect(try Data(contentsOf: arquivo) == antes)
        #expect(try loja.nomear("aaaaaaaa-1111", nome: String(repeating: "x", count: 40)).count == 40)
    }

    @Test func nomearOMesmoNomeDaPropriaContaPassa() throws {
        let (loja, base) = try loja(ativa: "aaaaaaaa-1111", estado: Self.estadoDoNome)
        defer { try? FileManager.default.removeItem(at: base) }
        #expect(try loja.nomear("aaaaaaaa-1111", nome: "VELHO") == "VELHO")
    }

    @Test func nomearComEstadoTortoRecusa() throws {
        let (loja, base) = try loja(ativa: "aaaaaaaa-1111", estado: "{")
        defer { try? FileManager.default.removeItem(at: base) }
        #expect(throws: ErroDeNome.estadoTorto) { try loja.nomear("aaaaaaaa-1111", nome: "Novo") }
        #expect(try String(contentsOf: loja.raiz.appendingPathComponent("estado.json"), encoding: .utf8) == "{")
    }

    @Test func nomearComTravaDePidVivoRecusaEDeMortoPassa() throws {
        let (loja, base) = try loja(ativa: "aaaaaaaa-1111", estado: Self.estadoDoNome)
        defer { try? FileManager.default.removeItem(at: base) }
        let trava = loja.raiz.appendingPathComponent("troca.lock")
        let arquivo = loja.raiz.appendingPathComponent("estado.json")
        let antes = try Data(contentsOf: arquivo)
        try "4242".write(to: trava, atomically: true, encoding: .utf8)
        #expect(throws: ErroDeNome.ocupado) { try loja.nomear("aaaaaaaa-1111", nome: "Novo", vivo: { $0 == 4242 }) }
        #expect(try Data(contentsOf: arquivo) == antes)
        #expect(try loja.nomear("aaaaaaaa-1111", nome: "Novo", vivo: { _ in false }) == "Novo")
    }

    @Test func desmarcarAtivaGravaVazio() throws {
        let (loja, base) = try loja(ativa: "aaaaaaaa-1111", estado: Self.estadoDoNome)
        defer { try? FileManager.default.removeItem(at: base) }
        try loja.desmarcarAtiva()
        let estado = try estadoLido(loja)
        #expect(estado["ativa"] == .texto(""))
        #expect(estado["desconhecido"] == .booleano(true))
        #expect(estado["contas"]?["aaaaaaaa-1111"]?["extra"] == .numero("7"))
    }

    @Test func removerTiraDaListaGuardaOLoginERecusaAEmUsoEATroca() throws {
        let (loja, base) = try loja(ativa: "aaaaaaaa-1111", estado: Self.estadoDoNome)
        defer { try? FileManager.default.removeItem(at: base) }
        try escrever("{}", em: loja.perfil("bbbbbbbb-2222").appendingPathComponent("config.json"))
        #expect(throws: ErroDeNome.emUso) { try loja.remover("aaaaaaaa-1111") }
        #expect(throws: ErroDeNome.contaDesconhecida) { try loja.remover("zzzzzzzz-9999") }
        try escrever("4242", em: loja.raiz.appendingPathComponent("troca.lock"))
        #expect(throws: ErroDeNome.ocupado) { try loja.remover("bbbbbbbb-2222", vivo: { $0 == 4242 }) }
        try loja.remover("bbbbbbbb-2222", agora: Date(timeIntervalSince1970: 1_800_000_000), vivo: { _ in false })
        #expect(try loja.contas().map(\.id) == ["aaaaaaaa-1111", "dddddddd-4444"])
        #expect(try estadoLido(loja)["desconhecido"] == .booleano(true))
        let fm = FileManager.default
        #expect(!fm.fileExists(atPath: loja.perfil("bbbbbbbb-2222").path))
        #expect(fm.fileExists(atPath: loja.raiz.appending(path: "removidas/bbbbbbbb-2222-1800000000/config.json").path))
    }
}
