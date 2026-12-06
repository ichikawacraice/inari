import Foundation
import Testing
@testable import InariNucleo

@Suite("Cotas")
struct CotasTests {
    @Test func usoForaDoIntervaloFicaEntreZeroECem() {
        #expect(Janela(uso: 1e300).uso == 100)
        #expect(Janela(uso: -5).uso == 0)
        #expect(Janela(uso: 100.4).uso == 100)
        #expect(Janela(uso: 0).uso == 0)
        #expect(Janela(uso: 100).uso == 100)
        #expect(Janela(uso: 42.5).uso == 42.5)
        #expect(Janela(uso: .nan).uso == 0)
        #expect(Janela(uso: .infinity).uso == 0)
    }

    @Test func corpoComUsoEnormeNaoPassaDeCem() throws {
        let corpo = Data(#"{"seven_day":{"utilization":1e300},"five_hour":{"utilization":-3}}"#.utf8)
        let cota = try #require(cotaDoCorpo(corpo, lidaEm: Date(timeIntervalSince1970: 0)))
        #expect(cota.semana.uso == 100)
        #expect(cota.cincoHoras?.uso == 0)
    }

    @Test func cacheComUsoEnormeNaoPassaDeCem() throws {
        let decodificador = JSONDecoder()
        decodificador.dateDecodingStrategy = .iso8601
        let json = Data(#"{"x":{"semana":{"uso":1e300}}}"#.utf8)
        let cache = try decodificador.decode([String: Cota].self, from: json)
        #expect(cache["x"]?.semana?.uso == 100)
    }

    @Test func formatoGravadoContinuaComUsoERenovaEm() throws {
        let codificador = JSONEncoder()
        codificador.dateEncodingStrategy = .iso8601
        let dados = try codificador.encode(Janela(uso: 10, renovaEm: Date(timeIntervalSince1970: 0)))
        let objeto = try #require(try JSONSerialization.jsonObject(with: dados) as? [String: Any])
        #expect(Set(objeto.keys) == ["uso", "renovaEm"])
    }
}
