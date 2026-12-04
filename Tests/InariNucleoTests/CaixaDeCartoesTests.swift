import Foundation
import Testing
@testable import InariNucleo

@Suite struct CaixaDeCartoesTests {
    private func caixaTemporaria() throws -> CaixaDeCartoes {
        let raiz = FileManager.default.temporaryDirectory
            .appending(path: "inari-caixa-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: raiz, withIntermediateDirectories: true)
        return CaixaDeCartoes(raiz: raiz)
    }

    private func gravar(_ caixa: CaixaDeCartoes, arquivo: String, _ json: String) throws {
        try FileManager.default.createDirectory(at: caixa.entrada, withIntermediateDirectories: true)
        try Data(json.utf8).write(to: caixa.entrada.appending(path: arquivo, directoryHint: .notDirectory))
    }

    private func json(
        id: String = "ICH-Q34", versao: Int = 1, titulo: String = "Seguir?",
        resposta: String = #"{"tipo":"texto","padrao":"Sim"}"#, criadoEm: String = "null", expiraEm: String = "null"
    ) -> String {
        """
        {"versao":\(versao),"id":"\(id)","origem":"kit","titulo":"\(titulo)","corpo":"Caso","seNaoDecidir":"Nada",
        "recomendacao":"Sim","projeto":"p","resposta":\(resposta),"criadoEm":\(criadoEm),"expiraEm":\(expiraEm),
        "extra":123}
        """
    }

    private let agora = Date(timeIntervalSince1970: 1_800_000_000)

    private func cartao(_ resposta: FormaDaResposta) -> CartaoDaCaixa {
        CartaoDaCaixa(
            id: "x", origem: "", titulo: "t", corpo: "", seNaoDecidir: nil, recomendacao: nil, projeto: nil,
            resposta: resposta, criadoEm: nil, expiraEm: nil)
    }

    @Test func cartaoValidoViraCartao() throws {
        let caixa = try caixaTemporaria()
        try gravar(caixa, arquivo: "ICH-Q34.json", json(criadoEm: #""2026-12-03T20:15:00-03:00""#))
        let cartoes = caixa.ler(agora: agora)
        #expect(cartoes.count == 1)
        let c = try #require(cartoes.first)
        #expect(c.id == "ICH-Q34")
        #expect(c.origem == "kit")
        #expect(c.titulo == "Seguir?")
        #expect(c.corpo == "Caso")
        #expect(c.seNaoDecidir == "Nada")
        #expect(c.recomendacao == "Sim")
        #expect(c.projeto == "p")
        #expect(c.resposta == .texto(padrao: "Sim"))
        #expect(c.criadoEm == ISO8601DateFormatter().date(from: "2026-12-03T20:15:00-03:00"))
        #expect(c.expiraEm == nil)
    }

    @Test func pastaAusenteDaListaVazia() throws {
        let caixa = try caixaTemporaria()
        #expect(caixa.ler(agora: agora).isEmpty)
        #expect(!FileManager.default.fileExists(atPath: caixa.entrada.path))
    }

    @Test func opcoesEOrigemECorpoAusentes() throws {
        let caixa = try caixaTemporaria()
        try gravar(
            caixa, arquivo: "a.json",
            #"{"versao":1,"id":"a","titulo":"T","resposta":{"tipo":"opcoes","opcoes":["A","B"],"padrao":"A"}}"#)
        let c = try #require(caixa.ler(agora: agora).first)
        #expect(c.origem == "")
        #expect(c.corpo == "")
        #expect(c.resposta == .opcoes(["A", "B"], padrao: "A"))
    }

    @Test func dataInvalidaViraAusente() throws {
        let caixa = try caixaTemporaria()
        try gravar(caixa, arquivo: "ICH-Q34.json", json(criadoEm: #""ontem""#, expiraEm: #""nunca""#))
        let c = try #require(caixa.ler(agora: agora).first)
        #expect(c.criadoEm == nil)
        #expect(c.expiraEm == nil)
    }

    @Test func dataComFracaoEAceita() throws {
        let caixa = try caixaTemporaria()
        try gravar(caixa, arquivo: "ICH-Q34.json", json(criadoEm: #""2026-12-03T20:15:00.250-03:00""#))
        #expect(try #require(caixa.ler(agora: agora).first).criadoEm != nil)
    }

    @Test func ordenaPorCriadoEm() throws {
        let caixa = try caixaTemporaria()
        try gravar(caixa, arquivo: "sem.json", json(id: "sem"))
        try gravar(caixa, arquivo: "novo.json", json(id: "novo", criadoEm: #""2026-12-03T21:00:00-03:00""#))
        try gravar(caixa, arquivo: "velho.json", json(id: "velho", criadoEm: #""2026-12-03T20:00:00-03:00""#))
        #expect(caixa.ler(agora: agora).map(\.id) == ["velho", "novo", "sem"])
    }

    @Test func recusaVersaoDesconhecida() throws {
        let caixa = try caixaTemporaria()
        try gravar(caixa, arquivo: "ICH-Q34.json", json(versao: 2))
        #expect(caixa.ler(agora: agora).isEmpty)
    }

    @Test func recusaSemTitulo() throws {
        let caixa = try caixaTemporaria()
        try gravar(caixa, arquivo: "a.json", #"{"versao":1,"id":"a","resposta":{"tipo":"aviso"}}"#)
        try gravar(caixa, arquivo: "b.json", json(id: "b", titulo: "   "))
        #expect(caixa.ler(agora: agora).isEmpty)
    }

    @Test func recusaTipoDesconhecido() throws {
        let caixa = try caixaTemporaria()
        try gravar(caixa, arquivo: "ICH-Q34.json", json(resposta: #"{"tipo":"executar"}"#))
        #expect(caixa.ler(agora: agora).isEmpty)
    }

    @Test func recusaOpcoesVazias() throws {
        let caixa = try caixaTemporaria()
        try gravar(caixa, arquivo: "a.json", json(id: "a", resposta: #"{"tipo":"opcoes","opcoes":[]}"#))
        try gravar(caixa, arquivo: "b.json", json(id: "b", resposta: #"{"tipo":"opcoes"}"#))
        try gravar(caixa, arquivo: "c.json", json(id: "c", resposta: #"{"tipo":"opcoes","opcoes":["A",""]}"#))
        #expect(caixa.ler(agora: agora).isEmpty)
    }

    @Test func recusaIdInseguro() throws {
        for id in ["../x", ".oculto", "a/b", "", "..", String(repeating: "a", count: 129)] {
            #expect(!idSeguroDaCaixa(id))
        }
        for id in ["ICH-Q34", "a.b_c-1", String(repeating: "a", count: 128)] {
            #expect(idSeguroDaCaixa(id))
        }
        let caixa = try caixaTemporaria()
        try gravar(caixa, arquivo: "...json", json(id: ".."))
        #expect(caixa.ler(agora: agora).isEmpty)
    }

    @Test func recusaNomeDiferenteDoId() throws {
        let caixa = try caixaTemporaria()
        try gravar(caixa, arquivo: "outro.json", json(id: "ICH-Q34"))
        #expect(caixa.ler(agora: agora).isEmpty)
    }

    @Test func ignoraOcultoEOutrasExtensoes() throws {
        let caixa = try caixaTemporaria()
        try gravar(caixa, arquivo: ".oculto.json", json(id: ".oculto"))
        try gravar(caixa, arquivo: "ICH-Q34.txt", json())
        #expect(caixa.ler(agora: agora).isEmpty)
    }

    @Test func jsonTortoIgnoradoOutrosSeguem() throws {
        let caixa = try caixaTemporaria()
        try gravar(caixa, arquivo: "torto.json", #"{"versao":1,"id":"torto","tit"#)
        try gravar(caixa, arquivo: "bom.json", json(id: "bom"))
        #expect(caixa.ler(agora: agora).map(\.id) == ["bom"])
        try gravar(caixa, arquivo: "torto.json", json(id: "torto"))
        #expect(Set(caixa.ler(agora: agora).map(\.id)) == ["bom", "torto"])
    }

    @Test func arquivoGrandeDemaisEIgnorado() throws {
        let caixa = try caixaTemporaria()
        let corpo = String(repeating: "x", count: limiteDaEntradaDaCaixa)
        try gravar(
            caixa, arquivo: "a.json",
            #"{"versao":1,"id":"a","titulo":"T","corpo":"\#(corpo)","resposta":{"tipo":"aviso"}}"#)
        #expect(caixa.ler(agora: agora).isEmpty)
    }

    @Test func expiradoNaoAparece() throws {
        let caixa = try caixaTemporaria()
        try gravar(caixa, arquivo: "velho.json", json(id: "velho", expiraEm: #""2020-01-01T00:00:00-03:00""#))
        try gravar(caixa, arquivo: "futuro.json", json(id: "futuro", expiraEm: #""2099-01-01T00:00:00-03:00""#))
        #expect(caixa.ler(agora: agora).map(\.id) == ["futuro"])
    }

    @Test func respondidoNaoAparece() throws {
        let caixa = try caixaTemporaria()
        try gravar(caixa, arquivo: "ICH-Q34.json", json())
        let c = try #require(caixa.ler(agora: agora).first)
        try caixa.responder(c, com: "Sim", agora: agora)
        #expect(caixa.ler(agora: agora).isEmpty)
        #expect(FileManager.default.fileExists(atPath: caixa.entrada.appending(path: "ICH-Q34.json").path))
    }

    @Test func saidaNoContrato() throws {
        let caixa = try caixaTemporaria()
        try gravar(caixa, arquivo: "ICH-Q34.json", json())
        let c = try #require(caixa.ler(agora: agora).first)
        let momento = ISO8601DateFormatter().date(from: "2026-12-04T09:15:00-03:00")!
        try caixa.responder(c, com: "Sim", agora: momento)
        let arquivo = caixa.saida.appending(path: "ICH-Q34.json")
        let objeto = try #require(
            JSONSerialization.jsonObject(with: Data(contentsOf: arquivo)) as? [String: Any])
        #expect(Set(objeto.keys) == ["versao", "id", "resposta", "respondidoEm"])
        #expect(objeto["versao"] as? Int == 1)
        #expect(objeto["id"] as? String == "ICH-Q34")
        #expect(objeto["resposta"] as? String == "Sim")
        #expect(objeto["respondidoEm"] as? String == "2026-12-04T09:15:00-03:00")
        let permissoes = try FileManager.default.attributesOfItem(atPath: arquivo.path)[.posixPermissions] as? Int
        #expect(permissoes == 0o600)
    }

    @Test func responderRecusaIdInseguro() throws {
        let caixa = try caixaTemporaria()
        let ruim = CartaoDaCaixa(
            id: "../fuga", origem: "", titulo: "t", corpo: "", seNaoDecidir: nil, recomendacao: nil,
            projeto: nil, resposta: .aviso, criadoEm: nil, expiraEm: nil)
        #expect(throws: (any Error).self) { try caixa.responder(ruim, com: "x", agora: agora) }
        #expect(!FileManager.default.fileExists(atPath: caixa.raiz.appending(path: "fuga.json").path))
    }

    @Test func recomendacao() {
        #expect(respostaDaRecomendacao(cartao(.texto(padrao: nil))) == "Sim, siga a recomendação.")
        #expect(respostaDaRecomendacao(cartao(.texto(padrao: "Vai"))) == "Vai")
        #expect(respostaDaRecomendacao(cartao(.opcoes(["A", "B"], padrao: "B"))) == "B")
        #expect(respostaDaRecomendacao(cartao(.opcoes(["A", "B"], padrao: "C"))) == nil)
        #expect(respostaDaRecomendacao(cartao(.opcoes(["A", "B"], padrao: nil))) == nil)
        #expect(respostaDaRecomendacao(cartao(.aviso)) == "Ciente")
    }

    @Test func caminhoDaCaixa() {
        #expect(Caminhos.caixa.path == Caminhos.pastaDeDados.appending(path: "caixa").path)
    }
}
