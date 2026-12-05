import Foundation
import Testing
@testable import InariNucleo

@Suite struct ModoReuniaoTests {
    private let t0 = Date(timeIntervalSince1970: 1_000_000)

    @Test func semSinalNaoEntra() {
        var d = DetectorDeReuniao()
        #expect(d.avaliar(SinaisDeReuniao(), automatico: true, em: t0) == nil)
    }

    @Test func cameraEntraNaHora() {
        var d = DetectorDeReuniao()
        #expect(d.avaliar(SinaisDeReuniao(camera: true), automatico: true, em: t0) == .camera)
    }

    @Test func microfoneEIndicador() {
        var d = DetectorDeReuniao()
        #expect(d.avaliar(SinaisDeReuniao(microfone: ["us.zoom.xos"]), automatico: true, em: t0) == .microfone)
        var e = DetectorDeReuniao()
        #expect(e.avaliar(SinaisDeReuniao(indicador: true), automatico: true, em: t0) == .tela)
        var f = DetectorDeReuniao()
        #expect(f.avaliar(SinaisDeReuniao(camera: true, microfone: ["us.zoom.xos"]), automatico: true, em: t0) == .camera)
    }

    @Test func saidaEsperaDezSegundos() {
        var d = DetectorDeReuniao()
        _ = d.avaliar(SinaisDeReuniao(camera: true), automatico: true, em: t0)
        #expect(d.avaliar(SinaisDeReuniao(), automatico: true, em: t0.addingTimeInterval(9)) == .camera)
        #expect(d.avaliar(SinaisDeReuniao(), automatico: true, em: t0.addingTimeInterval(10)) == nil)
    }

    @Test func automaticoDesligadoIgnoraSinais() {
        var d = DetectorDeReuniao()
        #expect(d.avaliar(SinaisDeReuniao(camera: true), automatico: false, em: t0) == nil)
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
        #expect(MotivoDaReuniao.camera.texto == "câmera ligada")
        #expect(MotivoDaReuniao.microfone.texto == "microfone em uso")
        #expect(MotivoDaReuniao.tela.texto == "tela compartilhada")
    }
}
