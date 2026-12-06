import Foundation
import Testing
@testable import InariNucleo

struct ControleDoAppTests {
    /// Revisão da INA-F87: um `pgrep` lento demais (prazo vencido) virava "Claude fechado", e a troca gravava o
    /// login com o app ainda aberto. Só o status 1 ("nada encontrado") quer dizer fechado.
    @Test func pgrepSemRespostaNaoDizQueOClaudeFechou() {
        #expect(ControleRealDoApp.rodandoPeloPgrep(.semResposta))
        #expect(ControleRealDoApp.rodandoPeloPgrep(.naoIniciou))
        #expect(ControleRealDoApp.rodandoPeloPgrep(.terminou(status: 0, saida: Data())))
        #expect(!ControleRealDoApp.rodandoPeloPgrep(.terminou(status: 1, saida: Data())))
    }
}
