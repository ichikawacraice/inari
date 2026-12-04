import Foundation
import Testing
@testable import InariNucleo

@Suite struct EscolhaDeTelaTests {
    private let mac = DescricaoDeTela(id: 1, nome: "Tela integrada", temNotch: true, principal: true, temMouse: false)
    private let ext = DescricaoDeTela(id: 2, nome: "LG HDR WQHD", temNotch: false, principal: false, temMouse: false)

    @Test func comNotchEscolheAComNotch() {
        #expect(escolherTela(.comNotch, entre: [mac, ext]) == 1)
    }

    @Test func nomeEscolheATelaPeloNome() {
        #expect(escolherTela(.nome("LG HDR WQHD"), entre: [mac, ext]) == 2)
    }

    @Test func nomeAusenteCaiNaPrincipalEVoltaSozinho() {
        #expect(escolherTela(.nome("LG HDR WQHD"), entre: [mac]) == 1)
        #expect(escolherTela(.nome("LG HDR WQHD"), entre: [mac, ext]) == 2)
    }

    @Test func nomeRepetidoVaiParaAPrimeira() {
        var outra = ext
        outra.id = 3
        #expect(escolherTela(.nome(ext.nome), entre: [mac, ext, outra]) == 2)
    }

    @Test func comNotchSemNotchCaiNaPrincipal() {
        var principal = ext
        principal.principal = true
        #expect(escolherTela(.comNotch, entre: [principal]) == 2)
    }

    @Test func mouseEscolheATelaDoMouse() {
        var comMouse = ext
        comMouse.temMouse = true
        #expect(escolherTela(.mouse, entre: [mac, comMouse]) == 2)
    }

    @Test func mouseSemTelaComMouseCaiNaPrincipal() {
        #expect(escolherTela(.mouse, entre: [mac, ext]) == 1)
    }

    @Test func principalEscolheAMarcada() {
        var principal = ext
        principal.principal = true
        var outra = mac
        outra.principal = false
        #expect(escolherTela(.principal, entre: [outra, principal]) == 2)
    }

    @Test func semPrincipalMarcadaVaiParaAPrimeira() {
        var a = mac
        a.principal = false
        #expect(escolherTela(.principal, entre: [ext, a]) == 2)
    }

    @Test func listaVaziaDevolveNil() {
        #expect(escolherTela(.comNotch, entre: []) == nil)
    }

    @Test func codigoVoltaIgual() {
        let casos: [PreferenciaDeTela] = [.comNotch, .nome("LG"), .nome("a:b:c"), .mouse, .principal]
        for caso in casos {
            #expect(PreferenciaDeTela(codigo: caso.codigo) == caso)
        }
    }

    @Test func codigoDesconhecidoViraComNotch() {
        #expect(PreferenciaDeTela(codigo: "lixo") == .comNotch)
    }

    @Test func jsonEUmTexto() throws {
        let dados = try JSONEncoder().encode([PreferenciaDeTela.nome("LG")])
        #expect(String(decoding: dados, as: UTF8.self) == "[\"nome:LG\"]")
        let volta = try JSONDecoder().decode([PreferenciaDeTela].self, from: dados)
        #expect(volta == [.nome("LG")])
    }
}
