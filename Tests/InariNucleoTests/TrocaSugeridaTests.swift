import Foundation
import Testing
@testable import InariNucleo

@Suite struct TrocaSugeridaTests {
    private func linha(
        _ id: String, ativa: Bool = false, salva: Bool = true, cinco: Double?, semana: Double?, semLeitura: Bool = false,
        semanaRenovaEm: Date? = nil, produto: Produto = .claude
    ) -> LinhaDeConta {
        LinhaDeConta(
            id: id, nome: id.capitalized, ativa: ativa, podeTrocar: salva && !ativa, cincoHoras: "", semana: "",
            leitura: "", semLeitura: semLeitura, usoCincoHoras: cinco, usoSemana: semana, semanaRenovaEm: semanaRenovaEm,
            produto: produto)
    }

    // MARK: - Por produto

    @Test func codexSoTrocaComCodex() {
        var vigia = VigiaDeTroca()
        let linhas = [
            linha("zeta", ativa: true, cinco: 90, semana: 10, produto: .codex),
            linha("outra", cinco: 10, semana: 10, produto: .codex),
            linha("claudia", cinco: 0, semana: 0),
        ]
        let s = vigia.avaliar(linhas, limite: 85, produto: .codex)
        #expect(s?.destino == "outra")
        #expect(s?.produto == .codex)
        #expect(s?.texto.hasPrefix("Codex · Conta ") == true)
    }

    @Test func claudeAtivaAbaixoDoLimiteNaoSugereMesmoComCodexAlta() {
        var vigia = VigiaDeTroca()
        let linhas = [
            linha("casa", ativa: true, cinco: 10, semana: 10),
            linha("zeta", ativa: true, cinco: 95, semana: 10, produto: .codex),
        ]
        #expect(vigia.avaliar(linhas, limite: 85, produto: .claude) == nil)
    }

    // MARK: - Conta com mais folga

    @Test func casoDoPrintSemanaQuaseCheiaNaoESugerida() {
        // agentes em 89% (5 h); izanagi tem 5 h em 0% mas a semana em 92%: não serve de destino.
        let linhas = [linha("agentes", ativa: true, cinco: 89, semana: 40), linha("izanagi", cinco: 0, semana: 92)]
        #expect(contaComMaisFolga(linhas) == nil)
    }

    @Test func ordenaPelaMaiorDasDuasCotas() {
        let linhas = [
            linha("casa", ativa: true, cinco: 87, semana: 40),
            linha("semanaAlta", cinco: 5, semana: 70), linha("equilibrada", cinco: 40, semana: 20),
        ]
        #expect(contaComMaisFolga(linhas)?.id == "equilibrada")
    }

    @Test func maiorCotaAPartirDe90FicaFora() {
        let linhas = [
            linha("cincoCheia", cinco: 90, semana: 0), linha("semanaCheia", cinco: 0, semana: 90),
            linha("livre", cinco: 60, semana: 89),
        ]
        #expect(contaComMaisFolga(linhas)?.id == "livre")
    }

    @Test func empateNaMaiorCotaVaiPelaSemanaQueRenovaAntes() {
        let cedo = Date(timeIntervalSince1970: 1_000)
        let tarde = Date(timeIntervalSince1970: 2_000)
        let linhas = [
            linha("a", cinco: 10, semana: 30, semanaRenovaEm: tarde),
            linha("b", cinco: 30, semana: 5, semanaRenovaEm: cedo),
        ]
        #expect(contaComMaisFolga(linhas)?.id == "b")
    }

    @Test func semLeituraNaoSalvaOuAtivaNaoSaoCandidatas() {
        let linhas = [
            linha("ativa", ativa: true, cinco: 0, semana: 0),
            linha("naoSalva", salva: false, cinco: 0, semana: 0),
            linha("semLeitura", cinco: 0, semana: 0, semLeitura: true),
        ]
        #expect(contaComMaisFolga(linhas) == nil)
    }

    @Test func planoSemJanelaDeCincoHorasUsaSoASemana() {
        let linhas = [linha("com", cinco: 5, semana: 10), linha("sem", cinco: nil, semana: 8)]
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
            contaEmUso: "casa", nomeEmUso: "Casa", uso: 87, janela: "5 h", destino: "work", nomeDestino: "Work",
            usoDestino: 12, janelaDestino: "5 h"))
    }

    @Test func disparaPelaSemanaDaContaEmUso() {
        var vigia = VigiaDeTroca()
        let linhas = [linha("casa", ativa: true, cinco: 10, semana: 87), linha("work", cinco: 12, semana: 30)]
        let s = vigia.avaliar(linhas, limite: 85)
        #expect(s?.janela == "semana")
        #expect(s?.uso == 87)
        #expect(s?.janelaDestino == "semana")
        #expect(s?.usoDestino == 30)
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
            contaEmUso: "c", nomeEmUso: "Casa", uso: 87.4, janela: "5 h", destino: "w", nomeDestino: "Work",
            usoDestino: 12.2, janelaDestino: "semana")
        #expect(s.texto == "Conta Casa está em 87% (5 h). A conta Work tem 12% (semana).")
    }

    @Test func textoSemDestino() {
        let s = SugestaoDeTroca(
            contaEmUso: "c", nomeEmUso: "Casa", uso: 87, janela: "semana", destino: nil, nomeDestino: nil,
            usoDestino: nil, janelaDestino: nil)
        #expect(s.texto == "Conta Casa está em 87% (semana). Nenhuma outra conta tem folga agora.")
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
