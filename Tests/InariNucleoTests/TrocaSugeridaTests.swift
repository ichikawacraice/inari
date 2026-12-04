import Foundation
import Testing
@testable import InariNucleo

@Suite struct TrocaSugeridaTests {
    private func linha(
        _ id: String, ativa: Bool = false, salva: Bool = true, cinco: Double?, semana: Double?, semLeitura: Bool = false
    ) -> LinhaDeConta {
        LinhaDeConta(
            id: id, nome: id.capitalized, ativa: ativa, podeTrocar: salva && !ativa, cincoHoras: "", semana: "",
            leitura: "", semLeitura: semLeitura, usoCincoHoras: cinco, usoSemana: semana)
    }

    // MARK: - Conta com mais folga

    @Test func escolheAMenorCincoHoras() {
        let linhas = [
            linha("casa", ativa: true, cinco: 87, semana: 40),
            linha("work", cinco: 30, semana: 10), linha("extra", cinco: 12, semana: 70),
        ]
        #expect(contaComMaisFolga(linhas)?.id == "extra")
    }

    @Test func empateNaCincoHorasVaiPelaMenorSemana() {
        let linhas = [linha("a", cinco: 10, semana: 60), linha("b", cinco: 10, semana: 20)]
        #expect(contaComMaisFolga(linhas)?.id == "b")
    }

    @Test func semanaAPartirDe95FicaFora() {
        let linhas = [linha("cheia", cinco: 0, semana: 95), linha("livre", cinco: 50, semana: 50)]
        #expect(contaComMaisFolga(linhas)?.id == "livre")
    }

    @Test func semLeituraNaoSalvaOuAtivaNaoSaoCandidatas() {
        let linhas = [
            linha("ativa", ativa: true, cinco: 0, semana: 0),
            linha("naoSalva", salva: false, cinco: 0, semana: 0),
            linha("semLeitura", cinco: 0, semana: 0, semLeitura: true),
        ]
        #expect(contaComMaisFolga(linhas) == nil)
    }

    @Test func planoSemJanelaDeCincoHorasContaComoZero() {
        let linhas = [linha("com", cinco: 5, semana: 10), linha("sem", cinco: nil, semana: 30)]
        #expect(contaComMaisFolga(linhas)?.id == "sem")
    }

    // MARK: - Gatilho

    private func cenario(emUso: Double, conta: String = "casa") -> [LinhaDeConta] {
        [linha(conta, ativa: true, cinco: emUso, semana: 40), linha("work", cinco: 12, semana: 10)]
    }

    @Test func disparaAoCruzarOLimiteComADestino() {
        var vigia = VigiaDeTroca()
        #expect(vigia.avaliar(cenario(emUso: 70), limite: 85) == nil)
        let s = vigia.avaliar(cenario(emUso: 87), limite: 85)
        #expect(s == SugestaoDeTroca(
            contaEmUso: "casa", nomeEmUso: "Casa", uso: 87, destino: "work", nomeDestino: "Work", usoDestino: 12))
    }

    @Test func naoRepeteEnquantoNaoCaiAbaixoDoRearme() {
        var vigia = VigiaDeTroca()
        #expect(vigia.avaliar(cenario(emUso: 86), limite: 85) != nil)
        #expect(vigia.avaliar(cenario(emUso: 88), limite: 85) == nil)
        #expect(vigia.avaliar(cenario(emUso: 84), limite: 85) == nil)
        #expect(vigia.avaliar(cenario(emUso: 86), limite: 85) == nil)
        #expect(vigia.avaliar(cenario(emUso: 79), limite: 85) == nil)
        #expect(vigia.avaliar(cenario(emUso: 86), limite: 85) != nil)
    }

    @Test func rearmaAoTrocarDeConta() {
        var vigia = VigiaDeTroca()
        #expect(vigia.avaliar(cenario(emUso: 90), limite: 85) != nil)
        #expect(vigia.avaliar(cenario(emUso: 90, conta: "outra"), limite: 85)?.contaEmUso == "outra")
    }

    @Test func semContaEmUsoOuSemLeituraNaoDispara() {
        var vigia = VigiaDeTroca()
        #expect(vigia.avaliar([linha("work", cinco: 99, semana: 10)], limite: 85) == nil)
        #expect(vigia.avaliar([linha("casa", ativa: true, cinco: nil, semana: 10)], limite: 85) == nil)
    }

    // MARK: - Texto

    @Test func textoComDestino() {
        let s = SugestaoDeTroca(
            contaEmUso: "c", nomeEmUso: "Casa", uso: 87.4, destino: "w", nomeDestino: "Work", usoDestino: 12.2)
        #expect(s.texto == "Conta Casa está em 87% (5 h). A conta Work tem 12%.")
    }

    @Test func textoSemDestino() {
        let s = SugestaoDeTroca(contaEmUso: "c", nomeEmUso: "Casa", uso: 87, destino: nil, nomeDestino: nil, usoDestino: nil)
        #expect(s.texto == "Conta Casa está em 87% (5 h). Nenhuma outra conta tem folga agora.")
    }

    // MARK: - Ajustes

    @Test func ajustesAntigosGanhamOPadraoDaTroca() throws {
        let antigo = Data(#"{"som":false}"#.utf8)
        let ajustes = try JSONDecoder().decode(AjustesDoInari.self, from: antigo)
        #expect(ajustes.sugerirTroca == true)
        #expect(ajustes.limiteDeTroca == 85)
        #expect(ajustes.som == false)
    }

    @Test func limiteForaDaFaixaVoltaParaDentro() throws {
        var a = AjustesDoInari()
        a.limiteDeTroca = 99
        let lido = try JSONDecoder().decode(AjustesDoInari.self, from: JSONEncoder().encode(a))
        #expect(lido.limiteDeTroca == 95)
    }
}
