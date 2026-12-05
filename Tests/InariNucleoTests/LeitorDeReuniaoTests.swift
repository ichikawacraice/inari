import Foundation
import Testing
@testable import InariNucleo

@Suite struct LeitorDeReuniaoTests {
    @Test func consultaDizSeHaTelaCompartilhada() {
        #expect(LeitorDeReuniao.ler(com: { true }) == SinaisDeReuniao(telaCompartilhada: true))
        #expect(LeitorDeReuniao.ler(com: { false }) == SinaisDeReuniao())
    }

    /// Sem o símbolo do SkyLight não há reserva: nada liga o modo sozinho.
    @Test func semConsultaNadaLiga() {
        #expect(LeitorDeReuniao.ler(com: nil) == SinaisDeReuniao())
    }

    @Test func lerNaoTrava() {
        _ = LeitorDeReuniao.ler()
        #expect(LeitorDeReuniao.disponivel, "SLSIsScreenWatcherPresent sumiu do SkyLight nesta versão do macOS")
    }
}
