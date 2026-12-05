import Foundation
import Testing
@testable import InariNucleo

@Suite struct TocandoAgoraTests {
    private let t0 = Date(timeIntervalSince1970: 1_000_000)

    private func faixa(_ titulo: String = "A", id: String = "1", tocando: Bool = true) -> FaixaTocando {
        FaixaTocando(titulo: titulo, artista: "Banda", tocando: tocando, id: id)
    }

    private func linha(_ texto: String) -> Data { Data(texto.utf8) }

    @Test func decodificaLinhaCompleta() throws {
        let json = #"{"titulo":"Faixa","artista":"Banda","album":"Disco","tocando":true,"pid":42,"id":"x1","capa":"AQID"}"#
        let esperada = FaixaTocando(titulo: "Faixa", artista: "Banda", album: "Disco", tocando: true, pid: 42, id: "x1", capa: Data([1, 2, 3]))
        #expect(try LeituraDaMidia.decodificar(linha(json)) == esperada)
    }

    @Test func camposAusentesTemPadrao() throws {
        let f = try LeituraDaMidia.decodificar(linha(#"{"titulo":"T","artista":"B"}"#))
        #expect(f == FaixaTocando(titulo: "T", artista: "B"))
    }

    @Test func decodificaProgresso() throws {
        let json = #"{"titulo":"T","artista":"B","tocando":true,"duracao":200,"decorrido":10,"instante":1000}"#
        let f = try #require(try LeituraDaMidia.decodificar(linha(json)))
        #expect(f.duracao == 200)
        #expect(f.decorrido == 10)
        #expect(f.instante == Date(timeIntervalSince1970: 1000))
    }

    @Test func progressoAndaSoTocando() {
        let base = Date(timeIntervalSince1970: 1000)
        var f = FaixaTocando(titulo: "T", artista: "B", tocando: true, duracao: 200, decorrido: 10, instante: base)
        #expect(f.progresso(em: base.addingTimeInterval(5)) == 15)
        #expect(f.progresso(em: base.addingTimeInterval(500)) == 200)
        #expect(f.progresso(em: base.addingTimeInterval(-50)) == 0)
        f.tocando = false
        #expect(f.progresso(em: base.addingTimeInterval(5)) == 10)
        #expect(FaixaTocando(titulo: "T", artista: "B").progresso(em: base) == nil)
    }

    @Test func linhaVaziaENadaTocando() throws {
        #expect(try LeituraDaMidia.decodificar(linha("{}")) == nil)
        #expect(try LeituraDaMidia.decodificar(linha(#"{"titulo":"","artista":""}"#)) == nil)
    }

    @Test func linhaInvalidaLanca() {
        #expect(throws: (any Error).self) { try LeituraDaMidia.decodificar(linha("oi")) }
    }

    @Test func capaGrandeDemaisCai() throws {
        let grande = Data(count: LeituraDaMidia.capaMaxima + 1).base64EncodedString()
        let f = try LeituraDaMidia.decodificar(linha(#"{"titulo":"T","artista":"B","capa":"\#(grande)"}"#))
        #expect(f != nil)
        #expect(f?.capa == nil)
    }

    @Test func notificacaoDoSpotify() {
        var info: [AnyHashable: Any] = ["Name": "A", "Artist": "B", "Album": "C", "Player State": "Paused", "Track ID": "spotify:track:1"]
        let f = LeituraDaMidia.deNotificacao(info)
        #expect(f?.tocando == false)
        #expect(f?.id == "spotify:track:1")
        #expect(f?.titulo == "A")
        info["Player State"] = "Playing"
        #expect(LeituraDaMidia.deNotificacao(info)?.tocando == true)
        info["Player State"] = "Stopped"
        #expect(LeituraDaMidia.deNotificacao(info) == nil)
        info["Player State"] = nil
        #expect(LeituraDaMidia.deNotificacao(info) == nil)
    }

    @Test func tocandoLigaTudo() {
        var d = DetectorDeMusica()
        let s = d.avaliar(faixa(), ligado: true, em: t0)
        #expect(s.faixa != nil)
        #expect(s.tocando)
        #expect(s.dancando)
    }

    @Test func desligadoNaoMostraNada() {
        var d = DetectorDeMusica()
        #expect(d.avaliar(faixa(), ligado: false, em: t0) == .nada)
    }

    @Test func religarNaoHerdaFone() {
        var d = DetectorDeMusica()
        _ = d.avaliar(faixa(), ligado: true, em: t0)
        _ = d.avaliar(faixa(), ligado: false, em: t0.addingTimeInterval(1))
        let s = d.avaliar(nil, ligado: true, em: t0.addingTimeInterval(2))
        #expect(s == .nada)
    }

    @Test func pausaCurtaMantemOFone() {
        var d = DetectorDeMusica()
        _ = d.avaliar(faixa(), ligado: true, em: t0)
        let pausada = faixa(tocando: false)
        let a = d.avaliar(pausada, ligado: true, em: t0.addingTimeInterval(5))
        #expect(a.dancando)
        #expect(!a.tocando)
        #expect(a.faixa != nil)
        let b = d.avaliar(pausada, ligado: true, em: t0.addingTimeInterval(11))
        #expect(!b.dancando)
        #expect(b.faixa != nil)
        let c = d.avaliar(pausada, ligado: true, em: t0.addingTimeInterval(301))
        #expect(c.faixa == nil)
    }

    @Test func pausadaQueNuncaTocouContaDaPrimeiraVista() {
        var d = DetectorDeMusica()
        let pausada = faixa(tocando: false)
        let a = d.avaliar(pausada, ligado: true, em: t0)
        #expect(a.faixa != nil)
        #expect(!a.dancando)
        #expect(d.avaliar(pausada, ligado: true, em: t0.addingTimeInterval(299)).faixa != nil)
        #expect(d.avaliar(pausada, ligado: true, em: t0.addingTimeInterval(301)).faixa == nil)
    }

    @Test func trocaDeFaixaNaoPisca() {
        var d = DetectorDeMusica()
        _ = d.avaliar(faixa("A", id: "1"), ligado: true, em: t0)
        let s = d.avaliar(faixa("B", id: "2"), ligado: true, em: t0.addingTimeInterval(1))
        #expect(s.faixa?.titulo == "B")
        #expect(s.tocando)
        #expect(s.dancando)
    }

    @Test func fonteSumiuSoltaOCartaoNaHora() {
        var d = DetectorDeMusica()
        _ = d.avaliar(faixa(), ligado: true, em: t0)
        let a = d.avaliar(nil, ligado: true, em: t0.addingTimeInterval(1))
        #expect(a.faixa == nil)
        #expect(!a.tocando)
        #expect(a.dancando)
        #expect(d.avaliar(nil, ligado: true, em: t0.addingTimeInterval(11)) == .nada)
    }
}
