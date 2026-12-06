import Testing
@testable import InariNucleo

@Suite struct GuiaDePrimeiraAberturaTests {
    @Test func abreSoNoAppLimpo() {
        #expect(deveAbrirGuia(guiaVisto: false, temHooks: false))
        #expect(!deveAbrirGuia(guiaVisto: true, temHooks: false))
        #expect(!deveAbrirGuia(guiaVisto: false, temHooks: true))
        #expect(!deveAbrirGuia(guiaVisto: true, temHooks: true))
    }

    @Test func ordemDosPassos() {
        #expect(PassoDoGuia.boasVindas.proximo == .hooks)
        #expect(PassoDoGuia.pronto.proximo == nil)
        #expect(PassoDoGuia.boasVindas.anterior == nil)
        #expect(PassoDoGuia.pronto.anterior == .basico)
        #expect(PassoDoGuia.boasVindas.numero == 1)
        #expect(PassoDoGuia.pronto.numero == 5)
    }
}
