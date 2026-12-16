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

    @Test func focoSeguraEAcabaNoPrazo() {
        var d = DetectorDeReuniao()
        d.ligarFoco(minutos: 25, em: t0)
        #expect(d.avaliar(SinaisDeReuniao(), automatico: true, em: t0.addingTimeInterval(1499)) == .foco)
        #expect(d.encerrarFoco(em: t0.addingTimeInterval(1499)) == false)
        #expect(d.encerrarFoco(em: t0.addingTimeInterval(1500)) == true)
        #expect(d.encerrarFoco(em: t0.addingTimeInterval(1501)) == false)
        #expect(d.avaliar(SinaisDeReuniao(), automatico: true, em: t0.addingTimeInterval(1500)) == nil)
    }

    @Test func reuniaoPassaNaFrenteEFocoVoltaSeTiverTempo() {
        var d = DetectorDeReuniao()
        d.ligarFoco(minutos: 25, em: t0)
        #expect(d.avaliar(SinaisDeReuniao(emEvento: true), automatico: false, em: t0.addingTimeInterval(60)) == .calendario)
        // Saiu da reunião: 10 s de histerese, depois o Foco volta.
        #expect(d.avaliar(SinaisDeReuniao(), automatico: false, em: t0.addingTimeInterval(65)) == .calendario)
        #expect(d.avaliar(SinaisDeReuniao(), automatico: false, em: t0.addingTimeInterval(70)) == .foco)
    }

    @Test func focoAcabaDentroDaReuniaoENaoVolta() {
        var d = DetectorDeReuniao()
        d.ligarFoco(minutos: 15, em: t0)
        #expect(d.avaliar(SinaisDeReuniao(emEvento: true), automatico: false, em: t0.addingTimeInterval(899)) == .calendario)
        #expect(d.encerrarFoco(em: t0.addingTimeInterval(900)) == true)
        #expect(d.avaliar(SinaisDeReuniao(emEvento: true), automatico: false, em: t0.addingTimeInterval(900)) == .calendario)
        #expect(d.avaliar(SinaisDeReuniao(), automatico: false, em: t0.addingTimeInterval(1000)) == nil)
    }

    @Test func focoEncerradoAntes() {
        var d = DetectorDeReuniao()
        #expect(d.encerrarFoco(antes: true, em: t0) == false)
        d.ligarFoco(minutos: 50, em: t0)
        #expect(d.encerrarFoco(antes: true, em: t0.addingTimeInterval(5)) == true)
        #expect(d.avaliar(SinaisDeReuniao(), automatico: false, em: t0.addingTimeInterval(5)) == nil)
    }

    @Test func textoDoResumoDoFoco() {
        #expect(ResumoDoFoco(avisos: 3, perguntas: 1).texto == "Foco encerrado: chegaram 3 avisos, 1 pergunta")
    }
}
