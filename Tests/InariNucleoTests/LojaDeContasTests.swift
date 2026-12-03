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
}
