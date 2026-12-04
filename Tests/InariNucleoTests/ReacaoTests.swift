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

    @Test func gestoSoEmRepouso() {
        var h = HumorDaRaposinha()
        h.pendenciasMudaram(para: 1)
        h.gesto(.olharDeLado)
        #expect(h.reacao == .ouvindo)
        h.pendenciasMudaram(para: 0)
        h.gesto(.olharDeLado)
        #expect(h.reacao == .olharDeLado)
        h.animacaoTerminou()
        #expect(h.reacao == .repouso)
    }

    /// Dois minutos parada, com o relógio da agenda somado à mão (nada de esperar de verdade).
    @Test(arguments: 0..<200 as Range<UInt64>)
    func doisMinutosTemGestosVariadosEPoucasPiscadas(semente: UInt64) {
        var gerador = GeradorFixo(semente: semente)
        var agenda = AgendaDoRepouso()
        var relogio: TimeInterval = 0
        var gestos: [Reacao] = []
        while true {
            let (espera, gesto) = agenda.proximo(usando: &gerador)
            relogio += espera
            if relogio > 120 { break }
            gestos.append(gesto)
        }
        #expect(Set(gestos).count >= 3, "\(gestos)")
        #expect(gestos.filter { $0 == .piscada }.count <= 12, "\(gestos)")
        #expect(zip(gestos, gestos.dropFirst()).allSatisfy { $0 != $1 }, "\(gestos)")
        #expect(gestos.allSatisfy(Reacao.gestosDeRepouso.contains))
    }

    @Test func esperaFicaEntreSeisEDezoitoSegundos() {
        var gerador = GeradorFixo(semente: 7)
        var agenda = AgendaDoRepouso()
        for _ in 0..<500 {
            let espera = agenda.proximo(usando: &gerador).espera
            #expect((6...18).contains(espera))
        }
    }

    @Test func piscadaEhUmTrechoSoDoArquivo() {
        #expect(Reacao.piscada.trecho == 1...14)
        #expect(Reacao.inclinarCabeca.arquivo == "03-ouvindo.webp")
        #expect(Reacao.inclinarCabeca.trecho == 1...47)
        #expect(Reacao.olharDeLado.movimento == .lado)
        #expect(Reacao.olharPraCima.movimento == .cima)
        #expect(Reacao.olharPraCima.arquivo == "00-repouso.png")
        #expect(Reacao.ouvindo.trecho == nil)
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

    @Test func alongarEhAnimacao() {
        #expect(Reacao.alongar.arquivo == "10-levantar-e-alongar.webp")
        #expect(Reacao.alongar.imagemParada == "10-levantar-e-alongar.png")
    }

    @Test func lembreteDeAguaToca() {
        var h = HumorDaRaposinha()
        h.pendenciasMudaram(para: 1)
        h.lembreteChegou(.agua)
        #expect(h.reacao == .beberAgua)
        h.animacaoTerminou()
        #expect(h.reacao == .ouvindo)
    }

    @Test func lembreteDeAlongarTocaEVolta() {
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

/// SplitMix64: sorteio repetível para o teste da agenda.
struct GeradorFixo: RandomNumberGenerator {
    private var estado: UInt64
    init(semente: UInt64) { estado = semente }
    mutating func next() -> UInt64 {
        estado &+= 0x9E37_79B9_7F4A_7C15
        var z = estado
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
