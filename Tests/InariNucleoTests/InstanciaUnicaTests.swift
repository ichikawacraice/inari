import Testing
@testable import InariNucleo

@Suite struct InstanciaUnicaTests {
    @Test func fechaAsOutrasEPoupaASi() {
        #expect(outrasInstancias([12242, 45099, 11835], atual: 45099) == [12242, 11835])
        #expect(outrasInstancias([45099], atual: 45099) == [])
        #expect(outrasInstancias([], atual: 45099) == [])
    }
}
