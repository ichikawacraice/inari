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

    @Test func beberAguaUsaArquivoProprio() {
        #expect(Reacao.beberAgua.arquivo == "09-beber-agua.webp")
        #expect(Reacao.beberAgua.imagemParada == "09-beber-agua.png")
    }

    @Test func alongarEhSoPose() {
        #expect(Reacao.alongar.arquivo == "10-levantar-e-alongar.png")
        #expect(Reacao.alongar.imagemParada == "10-levantar-e-alongar.png")
        #expect(Reacao.alongar.soPose)
        #expect(Reacao.allCases.filter(\.soPose) == [.alongar])
    }

    @Test func lembreteDeAguaToca() {
        var h = HumorDaRaposinha()
        h.pendenciasMudaram(para: 1)
        h.lembreteChegou(.agua)
        #expect(h.reacao == .beberAgua)
        h.animacaoTerminou()
        #expect(h.reacao == .ouvindo)
    }

    @Test func lembreteDeAlongarMostraPose() {
        var h = HumorDaRaposinha()
        h.lembreteChegou(.alongar)
        #expect(h.reacao == .alongar)
        h.animacaoTerminou()
        #expect(h.reacao == .repouso)
    }

    @Test func confirmarComemora() {
        var h = HumorDaRaposinha()
        h.lembreteChegou(.agua)
        h.lembreteConfirmado()
        #expect(h.reacao == .comemoracao)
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
