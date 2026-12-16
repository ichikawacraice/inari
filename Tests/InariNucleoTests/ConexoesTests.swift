import Testing
@testable import InariNucleo

@Suite struct ConexoesTests {
    @Test func sugereODetectadoDesligado() {
        let tudo = ConexoesDetectadas(orca: true, claudeCode: true, codex: true, kit: true)
        #expect(conexoesASugerir(tudo, orcaLigado: false, hooksDoClaude: false, hooksDoCodex: false) == [.orca, .claudeCode, .codex])
        // Orca ligado cobre as sessões: hooks não são sugeridos.
        #expect(conexoesASugerir(tudo, orcaLigado: true, hooksDoClaude: false, hooksDoCodex: false) == [])
        let semOrca = ConexoesDetectadas(orca: false, claudeCode: true, codex: false, kit: false)
        #expect(conexoesASugerir(semOrca, orcaLigado: true, hooksDoClaude: false, hooksDoCodex: false) == [.claudeCode])
        #expect(conexoesASugerir(semOrca, orcaLigado: true, hooksDoClaude: true, hooksDoCodex: false) == [])
    }
}
