import InariNucleo
import Testing

@Suite struct FechoDaIlhaTests {
    @Test func semFixarTodoMotivoFecha() {
        for motivo in MotivoDeFechar.allCases { #expect(fecha(por: motivo, fixada: false)) }
    }

    @Test func fixadaSoFechaPeloRecolherOuPeloAtalho() {
        let fecham = MotivoDeFechar.allCases.filter { fecha(por: $0, fixada: true) }
        #expect(fecham == [.recolher, .atalho])
    }
}
