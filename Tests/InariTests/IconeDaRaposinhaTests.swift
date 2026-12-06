import Testing
@testable import Inari

/// Solta, a pílula mostra a raposinha parada (INA-F84): o quadro de repouso do kit tem de carregar.
@MainActor
struct IconeDaRaposinhaTests {
    @Test func iconeParadoCarregaDoKit() throws {
        let imagem = try #require(IconeDaRaposinha.imagem)
        #expect(imagem.width > 0 && imagem.height > 0)
    }
}
