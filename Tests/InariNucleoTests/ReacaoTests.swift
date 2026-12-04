import Foundation
import Testing
@testable import InariNucleo

@Suite struct ReacaoTests {
    private let base = Date(timeIntervalSince1970: 1_000)

    @Test func semPendenciaRepousa() {
        var h = HumorDaRaposinha()
        h.pendenciasMudaram(para: 0)
        #expect(h.reacao == .repouso)
    }

    @Test func comPendenciaOuve() {
        var h = HumorDaRaposinha()
        h.pendenciasMudaram(para: 1)
        #expect(h.reacao == .ouvindo)
    }

    @Test func umCliqueFazCarinho() {
        var h = HumorDaRaposinha()
        h.clique(em: base)
        #expect(h.reacao == .carinho)
    }

    @Test func tresCliquesRapidosResmunga() {
        var h = HumorDaRaposinha()
        for ms in [0, 200, 400] { h.clique(em: base.addingTimeInterval(Double(ms) / 1000)) }
        #expect(h.reacao == .resmungo)
    }

    @Test func tresCliquesLentosNaoResmunga() {
        var h = HumorDaRaposinha()
        for ms in [0, 500, 1000] { h.clique(em: base.addingTimeInterval(Double(ms) / 1000)) }
        #expect(h.reacao == .carinho)
    }

    @Test func terminaEVoltaABase() {
        var h = HumorDaRaposinha()
        h.pendenciasMudaram(para: 2)
        h.clique(em: base)
        #expect(h.reacao == .carinho)
        h.animacaoTerminou()
        #expect(h.reacao == .ouvindo)
    }

    @Test func piscaSoEmRepouso() {
        var h = HumorDaRaposinha()
        h.pendenciasMudaram(para: 1)
        h.horaDePiscar()
        #expect(h.reacao == .ouvindo)
        h.pendenciasMudaram(para: 0)
        h.horaDePiscar()
        #expect(h.reacao == .piscada)
    }

    @Test func cotaPertoPoeTristeNaBaseSemPendencia() {
        var h = HumorDaRaposinha()
        h.cotaMudou(perto: true)
        #expect(h.reacao == .triste)
        h.cotaMudou(perto: false)
        #expect(h.reacao == .repouso)
    }

    @Test func pendenciaVenceATristeza() {
        var h = HumorDaRaposinha()
        h.cotaMudou(perto: true)
        h.pendenciasMudaram(para: 1)
        #expect(h.reacao == .ouvindo)
        h.cotaMudou(perto: true)
        #expect(h.reacao == .ouvindo)
        h.pendenciasMudaram(para: 0)
        #expect(h.reacao == .triste)
    }

    @Test func todoArquivoExiste() {
        let pasta = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/Inari/Recursos/raposinha")
        for r in Reacao.allCases {
            #expect(FileManager.default.fileExists(atPath: pasta.appendingPathComponent(r.arquivo).path), "\(r.arquivo)")
            #expect(FileManager.default.fileExists(atPath: pasta.appendingPathComponent(r.imagemParada).path), "\(r.imagemParada)")
        }
    }
}
