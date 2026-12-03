import Testing
@testable import InariNucleo

@Suite struct VersaoTests {
    @Test func versaoAtual() {
        #expect(Versao.atual == "0.1.0")
    }
}
