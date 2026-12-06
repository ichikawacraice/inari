import Foundation
import Testing
@testable import InariNucleo

@Suite struct AjustesDoInariTests {
    private func decodificar(_ json: String) throws -> AjustesDoInari {
        try JSONDecoder().decode(AjustesDoInari.self, from: Data(json.utf8))
    }

    @Test func pediuAcessibilidadeAusenteEhFalso() throws {
        #expect(try decodificar("{}").pediuAcessibilidade == false)
        var a = AjustesDoInari()
        a.pediuAcessibilidade = true
        let volta = try JSONDecoder().decode(AjustesDoInari.self, from: JSONEncoder().encode(a))
        #expect(volta.pediuAcessibilidade)
    }

    @Test func reuniaoAutomaticaPadraoEVolta() throws {
        #expect(try decodificar("{}").reuniaoAutomatica)
        var a = AjustesDoInari()
        a.reuniaoAutomatica = false
        let volta = try JSONDecoder().decode(AjustesDoInari.self, from: JSONEncoder().encode(a))
        #expect(!volta.reuniaoAutomatica)
    }

    @Test func guiaVistoAusenteEhFalsoEVolta() throws {
        #expect(try decodificar("{}").guiaVisto == false)
        var a = AjustesDoInari()
        a.guiaVisto = true
        let volta = try JSONDecoder().decode(AjustesDoInari.self, from: JSONEncoder().encode(a))
        #expect(volta.guiaVisto)
    }

    @Test func avisarDonasPadraoEVolta() throws {
        #expect(try decodificar("{}").avisarDonas)
        var a = AjustesDoInari()
        a.avisarDonas = false
        let volta = try JSONDecoder().decode(AjustesDoInari.self, from: JSONEncoder().encode(a))
        #expect(!volta.avisarDonas)
    }

    @Test func retomarPorCotaAusenteEhVerdadeiro() throws {
        #expect(try decodificar("{}").retomarPorCota)
        var a = AjustesDoInari()
        a.retomarPorCota = false
        let volta = try JSONDecoder().decode(AjustesDoInari.self, from: JSONEncoder().encode(a))
        #expect(!volta.retomarPorCota)
    }

    @Test func musicaVemLigadaEAusenteVaiParaOPadrao() throws {
        #expect(AjustesDoInari().musica)
        #expect(try decodificar("{}").musica)
        var a = AjustesDoInari()
        a.musica = false
        let volta = try JSONDecoder().decode(AjustesDoInari.self, from: JSONEncoder().encode(a))
        #expect(!volta.musica)
    }

    @Test func padroes() {
        let a = AjustesDoInari()
        #expect(a.modo == .normal)
        #expect(a.tela == .comNotch)
        #expect(a.abrirSozinha && a.fecharSozinha && a.som && a.mostrarCota)
        #expect(a.lembretes == ConfigDeLembretes())
    }

    @Test func soModoCompacto() throws {
        var esperado = AjustesDoInari()
        esperado.modo = .compacto
        #expect(try decodificar(#"{"modo":"compacto"}"#) == esperado)
    }

    @Test func objetoVazioDaPadroes() throws {
        #expect(try decodificar("{}") == AjustesDoInari())
    }

    @Test func lembretesDecodificadosSaoNormalizados() throws {
        let a = try decodificar(#"{"lembretes":{"minutosAgua":5}}"#)
        #expect(a.lembretes.minutosAgua == 15)
        var esperado = ConfigDeLembretes()
        esperado.minutosAgua = 15
        #expect(a.lembretes == esperado)
    }

    @Test func telaPorNome() throws {
        #expect(try decodificar(#"{"tela":"nome:LG"}"#).tela == .nome("LG"))
    }

    @Test func idaEVoltaPreservaTudo() throws {
        var a = AjustesDoInari()
        a.modo = .compacto
        a.tela = .nome("LG")
        a.abrirSozinha = false
        a.fecharSozinha = false
        a.som = false
        a.mostrarCota = false
        a.lembretes.agua = false
        a.lembretes.minutosAlongar = 90
        a.lembretes.dias = [2, 4]
        let dados = try JSONEncoder().encode(a)
        #expect(try JSONDecoder().decode(AjustesDoInari.self, from: dados) == a)
    }

    @Test func fixarAbertaComecaDesligadoESobrevive() throws {
        #expect(AjustesDoInari().fixarAberta == false)
        #expect(try decodificar(#"{"som":false}"#).fixarAberta == false)
        var a = AjustesDoInari()
        a.fixarAberta = true
        let dados = try JSONEncoder().encode(a)
        #expect(try JSONDecoder().decode(AjustesDoInari.self, from: dados).fixarAberta)
    }

    @Test func usoNaBarraComecaDesligadoESobrevive() throws {
        #expect(AjustesDoInari().usoNaBarra == false)
        #expect(try decodificar("{}").usoNaBarra == false)
        var a = AjustesDoInari()
        a.usoNaBarra = true
        let dados = try JSONEncoder().encode(a)
        #expect(try JSONDecoder().decode(AjustesDoInari.self, from: dados).usoNaBarra)
    }

    @Test func atalhoPadrao() {
        #expect(AjustesDoInari().atalho == .controleOpcaoI)
    }

    @Test func atalhoDesconhecidoViraPadrao() throws {
        let a = try decodificar(#"{"atalho":"xyz","som":false}"#)
        #expect(a.atalho == AjustesDoInari().atalho)
        #expect(a.som == false)
    }

    @Test func atalhoDesligadoIdaEVolta() throws {
        var a = AjustesDoInari()
        a.atalho = .desligado
        let dados = try JSONEncoder().encode(a)
        #expect(try JSONDecoder().decode(AjustesDoInari.self, from: dados).atalho == .desligado)
    }

    @Test func raposinhaSoltaAusenteEhDesligadaEVolta() throws {
        let vazio = try decodificar("{}")
        #expect(!vazio.raposinhaSolta)
        #expect(vazio.posicaoDaRaposinha == nil)
        var a = AjustesDoInari()
        a.raposinhaSolta = true
        a.posicaoDaRaposinha = PontoNaTela(x: 120, y: 340)
        let volta = try JSONDecoder().decode(AjustesDoInari.self, from: JSONEncoder().encode(a))
        #expect(volta.raposinhaSolta)
        #expect(volta.posicaoDaRaposinha == PontoNaTela(x: 120, y: 340))
    }
}
