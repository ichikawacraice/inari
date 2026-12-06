import Foundation
import Testing
@testable import InariNucleo

private actor RodadorFalsoDePRs: RodadorDeGh {
    private var fila: [SaidaDeProcesso?]
    private(set) var chamadas: [[String]] = []

    init(_ fila: [SaidaDeProcesso?]) { self.fila = fila }

    func rodar(_ argumentos: [String]) async -> SaidaDeProcesso? {
        chamadas.append(argumentos)
        return fila.isEmpty ? nil : fila.removeFirst()
    }
}

@Suite struct PRsDoGitHubTests {
    private let json = """
        {"data":{"viewer":{
          "abertos":{"nodes":[
            {"id":"p1","commits":{"nodes":[{"commit":{"statusCheckRollup":{"state":"SUCCESS"}}}]}},
            {"id":"p2","commits":{"nodes":[{"commit":{"statusCheckRollup":{"state":"FAILURE"}}}]}},
            {"id":"p3","commits":{"nodes":[{"commit":{"statusCheckRollup":{"state":"ERROR"}}}]}},
            {"id":"p4","commits":{"nodes":[{"commit":{"statusCheckRollup":{"state":"PENDING"}}}]}},
            {"id":"p5","commits":{"nodes":[{"commit":{"statusCheckRollup":null}}]}},
            {"id":"p6","commits":{"nodes":[]}},
            {"commits":{"nodes":[]}}
          ]},
          "integrados":{"nodes":[{"id":"m1"}]}
        }}}
        """

    private func retrato(_ s: [String: SituacaoDoPR]) -> RetratoDosPRs { RetratoDosPRs(s) }

    @Test func primeiraLeituraNaoDispara() {
        var vigia = VigiaDePRs()
        #expect(vigia.ver(retrato(["a": .integrado, "b": .aberto(.falhou)])) == [])
    }

    @Test func abertoQueViraIntegradoDisparaUmaVez() {
        var vigia = VigiaDePRs()
        #expect(vigia.ver(retrato(["a": .aberto(.passou)])) == [])
        #expect(vigia.ver(retrato(["a": .integrado])) == [.prIntegrado])
        #expect(vigia.ver(retrato(["a": .integrado])) == [])
    }

    @Test func ciQuePassaAFalharDisparaPorMudanca() {
        var vigia = VigiaDePRs()
        _ = vigia.ver(retrato(["a": .aberto(.pendente)]))
        #expect(vigia.ver(retrato(["a": .aberto(.falhou)])) == [.ciFalhou])
        #expect(vigia.ver(retrato(["a": .aberto(.falhou)])) == [])
        #expect(vigia.ver(retrato(["a": .aberto(.pendente)])) == [])
        #expect(vigia.ver(retrato(["a": .aberto(.falhou)])) == [.ciFalhou])
    }

    @Test func prNovoJaFalhandoNaoDispara() {
        var vigia = VigiaDePRs()
        _ = vigia.ver(retrato(["a": .aberto(.passou)]))
        #expect(vigia.ver(retrato(["a": .aberto(.passou), "b": .aberto(.falhou)])) == [])
    }

    @Test func doisPRsDoMesmoTipoDisparamUmaVezEOsDoisTiposNaOrdem() {
        var vigia = VigiaDePRs()
        _ = vigia.ver(retrato(["a": .aberto(.passou), "b": .aberto(.passou), "c": .aberto(.passou)]))
        let eventos = vigia.ver(retrato(["a": .integrado, "b": .integrado, "c": .aberto(.falhou)]))
        #expect(eventos == [.ciFalhou, .prIntegrado])
    }

    @Test func esquecerVoltaAPrimeiraLeitura() {
        var vigia = VigiaDePRs()
        _ = vigia.ver(retrato(["a": .aberto(.passou)]))
        vigia.esquecer()
        #expect(vigia.ver(retrato(["a": .integrado])) == [])
    }

    @Test func interpretaAsDuasListas() {
        let r = retratoDosPRs(deJSON: Data(json.utf8))
        #expect(r == retrato([
            "p1": .aberto(.passou), "p2": .aberto(.falhou), "p3": .aberto(.falhou),
            "p4": .aberto(.pendente), "p5": .aberto(.nenhum), "p6": .aberto(.nenhum),
            "m1": .integrado,
        ]))
    }

    @Test func integradoVenceNasDuasListas() {
        let dados = Data(#"{"data":{"viewer":{"abertos":{"nodes":[{"id":"x"}]},"integrados":{"nodes":[{"id":"x"}]}}}}"#.utf8)
        #expect(retratoDosPRs(deJSON: dados) == retrato(["x": .integrado]))
    }

    @Test func jsonSemViewerEhNil() {
        #expect(retratoDosPRs(deJSON: Data(#"{"errors":[{"message":"x"}]}"#.utf8)) == nil)
        #expect(retratoDosPRs(deJSON: Data("nao é json".utf8)) == nil)
    }

    @Test func leitorDevolveNilQuandoOGhFalha() async {
        let falho = RodadorFalsoDePRs([SaidaDeProcesso(status: 1, stdout: Data(json.utf8))])
        #expect(await LeitorDePRs(rodador: falho).ler() == nil)
        #expect(await LeitorDePRs(rodador: nil).ler() == nil)
        #expect(await LeitorDePRs(rodador: RodadorFalsoDePRs([nil])).ler() == nil)
    }

    @Test func leitorChamaGraphql() async {
        let falso = RodadorFalsoDePRs([SaidaDeProcesso(status: 0, stdout: Data(json.utf8))])
        let r = await LeitorDePRs(rodador: falso).ler()
        #expect(r != nil)
        #expect(await falso.chamadas.first?.prefix(3) == ["api", "graphql", "-f"])
    }
}
