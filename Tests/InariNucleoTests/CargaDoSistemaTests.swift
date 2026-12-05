import Foundation
import Testing
@testable import InariNucleo

@Suite struct CargaDoSistemaTests {
    @Test func porcentoDeCPUConta() {
        let antes = TicksDeCPU(usuario: 10, sistema: 10, nice: 0, ocioso: 80)
        let depois = TicksDeCPU(usuario: 40, sistema: 20, nice: 0, ocioso: 140)
        #expect(porcentoDeCPU(antes: antes, depois: depois) == 40)
    }

    @Test func semCrescimentoDoTotalEhNil() {
        let t = TicksDeCPU(usuario: 10, sistema: 10, nice: 0, ocioso: 80)
        #expect(porcentoDeCPU(antes: t, depois: t) == nil)
    }

    @Test func contadorQueVoltaEhNil() {
        let antes = TicksDeCPU(usuario: 10, sistema: 10, nice: 0, ocioso: 80)
        let depois = TicksDeCPU(usuario: 50, sistema: 20, nice: 0, ocioso: 70)
        #expect(porcentoDeCPU(antes: antes, depois: depois) == nil)
    }

    @Test func memoriaUsadaSomaAsParcelas() {
        #expect(memoriaUsada(internas: 100, purgaveis: 20, presas: 30, comprimidas: 10, tamanhoDaPagina: 4096) == 120 * 4096)
    }

    @Test func purgaveisMaioresQueInternasNaoFicamNegativas() {
        #expect(memoriaUsada(internas: 5, purgaveis: 20, presas: 3, comprimidas: 2, tamanhoDaPagina: 10) == 50)
    }

    @Test func leitorRealPrimeiraELeituraSemCPU() {
        let leitor = LeitorDeCarga()
        let a = leitor.ler()
        #expect(a.cpu == nil)
        #expect(a.memoriaTotal > 0)
        #expect(a.memoria > 0 && a.memoria <= a.memoriaTotal)
        let b = leitor.ler()
        if let cpu = b.cpu { #expect((0...100).contains(cpu)) }
    }

    @Test func textoDaBarra() {
        let c = CargaDoSistema(cpu: 12, memoria: 20_000_000_000, memoriaTotal: 32_000_000_000)
        #expect(textoDaCargaNaBarra(c) == "CPU \(textoDePorcento(12)) · \(textoDeBytes(20_000_000_000))")
        let s = CargaDoSistema(cpu: nil, memoria: 20_000_000_000, memoriaTotal: 32_000_000_000)
        #expect(textoDaCargaNaBarra(s).hasPrefix("CPU – · "))
    }
}
