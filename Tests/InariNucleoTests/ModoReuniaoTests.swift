import Foundation
import Testing
@testable import InariNucleo

@Suite struct ModoReuniaoTests {
    private let t0 = Date(timeIntervalSince1970: 1_000_000)

    @Test func semSinalNaoEntra() {
        var d = DetectorDeReuniao()
        #expect(d.avaliar(SinaisDeReuniao(), automatico: true, em: t0) == nil)
    }

    @Test func telaCompartilhadaEntraNaHora() {
        var d = DetectorDeReuniao()
        #expect(d.avaliar(SinaisDeReuniao(telaCompartilhada: true), automatico: true, em: t0) == .tela)
    }

    @Test func saidaEsperaDezSegundos() {
        var d = DetectorDeReuniao()
        _ = d.avaliar(SinaisDeReuniao(telaCompartilhada: true), automatico: true, em: t0)
        #expect(d.avaliar(SinaisDeReuniao(), automatico: true, em: t0.addingTimeInterval(9)) == .tela)
        #expect(d.avaliar(SinaisDeReuniao(), automatico: true, em: t0.addingTimeInterval(10)) == nil)
    }

    @Test func automaticoDesligadoIgnoraSinais() {
        var d = DetectorDeReuniao()
        #expect(d.avaliar(SinaisDeReuniao(telaCompartilhada: true), automatico: false, em: t0) == nil)
    }

    @Test func eventoDoCalendarioLigaMesmoSemAutomatico() {
        var d = DetectorDeReuniao()
        #expect(d.avaliar(SinaisDeReuniao(emEvento: true), automatico: false, em: t0) == .calendario)
        #expect(d.avaliar(SinaisDeReuniao(), automatico: false, em: t0.addingTimeInterval(10)) == nil)
    }

    @Test func manualDuraUmaHora() {
        var d = DetectorDeReuniao()
        d.ligarManual(em: t0)
        #expect(d.avaliar(SinaisDeReuniao(), automatico: false, em: t0.addingTimeInterval(3599)) == .manual)
        #expect(d.avaliar(SinaisDeReuniao(), automatico: false, em: t0.addingTimeInterval(3600)) == nil)
        d.ligarManual(em: t0)
        d.desligarManual()
        #expect(d.avaliar(SinaisDeReuniao(), automatico: false, em: t0.addingTimeInterval(10)) == nil)
    }

    @Test func pedeAtencaoDepoisDeCincoMinutos() {
        #expect(!pedeAtencao(pedidosCriadosEm: [t0], em: t0.addingTimeInterval(299)))
        #expect(pedeAtencao(pedidosCriadosEm: [t0], em: t0.addingTimeInterval(300)))
        #expect(!pedeAtencao(pedidosCriadosEm: [], em: t0))
    }

    @Test func textosDosMotivos() {
        #expect(MotivoDaReuniao.manual.texto == "modo reunião")
        #expect(MotivoDaReuniao.tela.texto == "tela compartilhada")
    }
}
