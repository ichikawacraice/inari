import Foundation
import Testing

@testable import InariNucleo

@Suite struct LojinhaTests {
    private let a = Roupa(pecas: [.fone])
    private let b = Roupa(pecas: [.oculos])
    private let c = Roupa(pecas: [.coroa])

    @Test func roupaOrdenaETiraConflito() {
        #expect(Roupa(pecas: [.coroa, .oculos, .bone]).pecas == [.oculos, .coroa])
    }

    @Test func guardarNaoDuplicaNemGuardaVazia() {
        var armario = Armario()
        armario.guardar(a)
        armario.guardar(a)
        armario.guardar(Roupa(pecas: []))
        #expect(armario.roupas == [a])
    }

    @Test func tirarRoupaDaLista() {
        var armario = Armario(roupas: [a, b])
        armario.tirar(a)
        #expect(armario.roupas == [b])
    }

    @Test func umaRoupaNaoReveza() {
        var g = GeradorFixo(semente: 1)
        let armario = Armario(roupas: [a])
        #expect(!armario.reveza)
        #expect(armario.proxima(depois: [], usando: &g) == nil)
    }

    @Test func duasRoupasRevezaParaAOutra() {
        var g = GeradorFixo(semente: 2)
        let armario = Armario(roupas: [a, b])
        #expect(armario.reveza)
        for _ in 0..<20 {
            #expect(armario.proxima(depois: a.pecas, usando: &g) == b)
        }
    }

    @Test func todasIguaisAVestidaNaoTroca() {
        var g = GeradorFixo(semente: 3)
        let armario = Armario(roupas: [a, a])
        #expect(armario.proxima(depois: a.pecas, usando: &g) == nil)
    }

    @Test func lookDaVezDuraEntreMinEMax() {
        var g = GeradorFixo(semente: 4)
        let armario = Armario(roupas: [a, b])
        let agora = Date(timeIntervalSince1970: 1_800_000_000)
        for _ in 0..<50 {
            let look = armario.lookDaVez(depois: a.pecas, em: agora, fator: 1, usando: &g)
            #expect(look?.pecas == b.pecas)
            let d = look!.ate.timeIntervalSince(agora)
            #expect(d >= GuardaRoupa.duracaoMinima && d <= GuardaRoupa.duracaoMaxima)
        }
        let rapido = armario.lookDaVez(depois: a.pecas, em: agora, fator: 2, usando: &g)!
        #expect(rapido.ate.timeIntervalSince(agora) <= GuardaRoupa.duracaoMaxima / 2)
        #expect(Armario(roupas: [a]).lookDaVez(depois: [], em: agora, fator: 1, usando: &g) == nil)
    }

    @Test func pecaDesconhecidaNoArquivoSome() throws {
        let json = #"{"roupas":[{"pecas":["coroa","nao-existe"]}]}"#
        let armario = try JSONDecoder().decode(Armario.self, from: Data(json.utf8))
        #expect(armario.roupas == [Roupa(pecas: [.coroa])])
    }

    @Test func roupaQueFicaVaziaSaiDaLista() throws {
        let json = #"{"roupas":[{"pecas":["nao-existe"]},{"pecas":["coroa"]}]}"#
        let armario = try JSONDecoder().decode(Armario.self, from: Data(json.utf8))
        #expect(armario.roupas == [Roupa(pecas: [.coroa])])
    }

    @Test func roupaEstragadaNaoDerrubaAsOutras() throws {
        let json = #"{"roupas":[{"pecas":null},{"pecas":["coroa"]}]}"#
        let armario = try JSONDecoder().decode(Armario.self, from: Data(json.utf8))
        #expect(armario.roupas == [Roupa(pecas: [.coroa])])
    }

    @Test func lerDistingueAusenteDeIlegivel() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "lojinha-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(Armario.ler(url) == .ausente)
        try Data("{quebrado".utf8).write(to: url)
        #expect(Armario.ler(url) == .ilegivel)
        let armario = Armario(roupas: [a])
        try armario.gravar(em: url)
        #expect(Armario.ler(url) == .lido(armario))
    }

    @Test func gravarECarregarIdaEVolta() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "lojinha-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let armario = Armario(roupas: [a, Roupa(pecas: [.coroa, .oculos])])
        try armario.gravar(em: url)
        #expect(Armario.carregar(url) == armario)
        #expect(Armario.carregar(url.appendingPathExtension("nada")) == nil)
    }

    @Test func provadorAlternaVesteETira() {
        #expect(Provador.alternar(.coroa, em: [.oculos]) == [.oculos, .coroa])
        #expect(Provador.alternar(.coroa, em: [.oculos, .coroa]) == [.oculos])
        #expect(Provador.alternar(.bone, em: [.coroa]) == [.bone])
    }

    @Test func provadorNaoCabeAQuarta() {
        let tres: [Acessorio] = [.oculos, .coroa, .cachecol]
        #expect(!Provador.cabe(.laco, em: tres))
        #expect(Provador.cabe(.bone, em: tres))
        #expect(Provador.cabe(.coroa, em: tres))
    }
}
