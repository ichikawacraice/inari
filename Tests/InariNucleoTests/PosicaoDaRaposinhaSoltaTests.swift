import CoreGraphics
import Testing
@testable import InariNucleo

@Suite struct PosicaoDaRaposinhaSoltaTests {
    private let tamanho = CGSize(width: 148, height: 148)
    private let principal = CGRect(x: 0, y: 0, width: 1440, height: 875)
    private let lateral = CGRect(x: 1440, y: 0, width: 1920, height: 1055)

    @Test func guardadaDentroDeUmaTelaFica() {
        let o = PosicaoDaRaposinhaSolta.origem(
            guardada: PontoNaTela(x: 1600, y: 200), tamanho: tamanho, telas: [principal, lateral], principal: principal)
        #expect(o == CGPoint(x: 1600, y: 200))
    }

    @Test func semGuardadaVaiParaOCantoDaPrincipal() {
        let o = PosicaoDaRaposinhaSolta.origem(guardada: nil, tamanho: tamanho, telas: [principal], principal: principal)
        #expect(o == CGPoint(x: 1440 - 148 - 40, y: 40))
    }

    @Test func guardadaNumaTelaQueSumiuVoltaAoCanto() {
        let o = PosicaoDaRaposinhaSolta.origem(
            guardada: PontoNaTela(x: 1600, y: 200), tamanho: tamanho, telas: [principal], principal: principal)
        #expect(o == CGPoint(x: 1440 - 148 - 40, y: 40))
    }

    @Test func guardadaMetadeForaVoltaAoCanto() {
        let o = PosicaoDaRaposinhaSolta.origem(
            guardada: PontoNaTela(x: 1400, y: 200), tamanho: tamanho, telas: [principal], principal: principal)
        #expect(o == CGPoint(x: 1440 - 148 - 40, y: 40))
    }
}
