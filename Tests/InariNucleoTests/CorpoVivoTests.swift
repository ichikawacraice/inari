import Foundation
import Testing
@testable import InariNucleo

@Suite struct CorpoVivoTests {
    @Test func respiraNoCiclo() {
        let quadros = CorpoVivo.quadrosDaRespiracao(40)
        #expect(abs(quadros[0] - 1) < 1e-9)
        #expect(abs(quadros[40] - 1) < 1e-9)
        #expect(abs((quadros.max() ?? 0) - (1 + CorpoVivo.amplitudeDaRespiracao)) < 1e-9)
        // Inspira mais rápido do que expira: o pico vem antes da metade do ciclo.
        #expect(quadros.firstIndex(of: quadros.max()!)! < 20)
    }

    @Test func inclinaParaOMouse() {
        #expect(CorpoVivo.atencao(mouseDX: 400) > 0.5)
        #expect(CorpoVivo.atencao(mouseDX: -400) < -0.5)
        #expect(CorpoVivo.atencao(mouseDX: nil) == 0)
        #expect(CorpoVivo.atencao(mouseDX: 0) == 0)
    }

    @Test func mouseLongeChamaMenos() {
        let perto = CorpoVivo.atencao(mouseDX: 700)
        let longe = CorpoVivo.atencao(mouseDX: 3000)
        #expect(perto == 1)
        #expect(abs(longe - 0.5) < 1e-9)
    }

    @Test func balancoPequeno() {
        #expect(CorpoVivo.amplitudeDoBalanco <= 1.2 + 1e-9)
    }
}
