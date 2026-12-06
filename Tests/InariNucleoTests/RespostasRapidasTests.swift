import Testing

@testable import InariNucleo

/// INA-F56: respostas rápidas deduzidas da última fala da sessão.
@Suite struct RespostasRapidasTests {
    @Test func letrasEmLinhas() {
        let fala = "Opções:\n**A)** primeira\n- B) segunda\n(C) terceira\nQual?"
        #expect(respostasRapidas(fala: fala, pergunta: "Qual?") == ["A", "B", "C"])
    }

    @Test func umaLetraSoNaoBasta() {
        #expect(respostasRapidas(fala: "A) única\nQual?", pergunta: "Qual?") == [])
    }

    @Test func letrasForaDeSequenciaNaoValem() {
        #expect(respostasRapidas(fala: "B) x\nC) y\nQual?", pergunta: "Qual?") == [])
    }

    @Test func tokensAeB() {
        #expect(respostasRapidas(fala: "Vou de A ou B?", pergunta: "Vou de A ou B?") == ["A", "B"])
    }

    @Test func simNaoPelaPrimeiraPalavra() {
        #expect(respostasRapidas(fala: "Posso mergear?", pergunta: "Posso mergear?") == ["Sim", "Não"])
    }

    @Test func simNaoExplicito() {
        #expect(respostasRapidas(fala: "Sigo (sim/não)?", pergunta: "Sigo (sim/não)?") == ["Sim", "Não"])
        #expect(respostasRapidas(fala: "Qual rota (S/N)?", pergunta: "Qual rota (S/N)?") == ["Sim", "Não"])
    }

    @Test func perguntaComOuNaoViraSimNao() {
        let p = "Quer que eu faça X ou Y?"
        #expect(respostasRapidas(fala: p, pergunta: p) == [])
    }

    @Test func semPerguntaNaoOferece() {
        #expect(respostasRapidas(fala: "A) x\nB) y", pergunta: nil) == [])
    }

    /// INA-F90: a pergunta em inglês também ganha os botões.
    @Test func perguntaEmInglesGanhaBotoes() {
        IdiomaDoApp.$forcado.withValue(.ingles) {
            #expect(respostasRapidas(fala: "Continue (yes/no)?", pergunta: "Continue (yes/no)?") == ["Yes", "No"])
            #expect(respostasRapidas(fala: "Should I merge it?", pergunta: "Should I merge it?") == ["Yes", "No"])
            #expect(respostasRapidas(fala: "Choose A or B?", pergunta: "Choose A or B?") == ["A", "B"])
            #expect(respostasRapidas(fala: "Which route or file?", pergunta: "Which route or file?") == [])
        }
    }
}
