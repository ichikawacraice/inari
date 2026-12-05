import Foundation
import Testing
@testable import InariNucleo

@Suite struct PrevisaoDeCotaTests {
    private let sp = TimeZone(identifier: "America/Sao_Paulo")!
    /// 21:30 em São Paulo (00:30 UTC do dia seguinte).
    private let agora = ISO8601DateFormatter().date(from: "2026-12-05T00:30:00Z")!

    private func minutos(_ m: Double) -> TimeInterval { m * 60 }

    /// `usos[i]` na leitura i, uma a cada `passo` min, a última em `agora`.
    private func serie(_ usos: [Double], passo: Double = 1, renova: TimeInterval = 90 * 60) -> [LeituraDeUso] {
        usos.enumerated().map { i, u in
            LeituraDeUso(
                em: agora.addingTimeInterval(-minutos(passo * Double(usos.count - 1 - i))), uso: u,
                renovaEm: agora.addingTimeInterval(renova))
        }
    }

    private func rampa(de: Double, ate: Double, n: Int = 11) -> [Double] {
        (0..<n).map { de + (ate - de) * Double($0) / Double(n - 1) }
    }

    // MARK: - preverFim

    @Test func rampaFirmePreve() {
        let p = preverFim(serie(rampa(de: 60, ate: 80)), agora: agora)
        #expect(p?.acabaEm == agora.addingTimeInterval(minutos(10)))
        #expect(p?.renovaEm == agora.addingTimeInterval(minutos(90)))
    }

    @Test func poucasLeiturasNaoPreve() {
        #expect(preverFim(serie([60, 70, 80], passo: 5), agora: agora) == nil)
    }

    @Test func espacoCurtoNaoPreve() {
        #expect(preverFim(serie([60, 64, 68, 72], passo: 2), agora: agora) == nil)
    }

    @Test func ritmoInstavelNaoPreve() {
        #expect(preverFim(serie([40, 70, 41, 72, 42, 75], passo: 2), agora: agora) == nil)
    }

    @Test func paradoNaoPreve() {
        #expect(preverFim(serie(Array(repeating: 50, count: 11)), agora: agora) == nil)
    }

    @Test func acabaDepoisDaRenovacaoNaoPreve() {
        #expect(preverFim(serie(rampa(de: 20, ate: 30), renova: 30 * 60), agora: agora) == nil)
    }

    @Test func leituraVelhaNaoPreve() {
        let depois = agora.addingTimeInterval(minutos(11))
        #expect(preverFim(serie(rampa(de: 60, ate: 80)), agora: depois) == nil)
    }

    // MARK: - HistoricoDeUso

    @Test func historicoIgnoraRepetidaEZeraNaRenovacao() {
        var h = HistoricoDeUso()
        let l = LeituraDeUso(em: agora, uso: 80, renovaEm: agora.addingTimeInterval(3600))
        h.registrar(conta: "a", l)
        h.registrar(conta: "a", l)
        #expect(h.leituras(conta: "a").count == 1)

        let caiu = LeituraDeUso(em: agora.addingTimeInterval(60), uso: 5, renovaEm: l.renovaEm)
        h.registrar(conta: "a", caiu)
        #expect(h.leituras(conta: "a") == [caiu])

        let nova = LeituraDeUso(
            em: agora.addingTimeInterval(120), uso: 6, renovaEm: l.renovaEm!.addingTimeInterval(5 * 3600))
        h.registrar(conta: "a", nova)
        #expect(h.leituras(conta: "a") == [nova])
    }

    @Test func historicoDescartaVelhas() {
        var h = HistoricoDeUso()
        let renova = agora.addingTimeInterval(3600)
        h.registrar(conta: "a", LeituraDeUso(em: agora.addingTimeInterval(-minutos(40)), uso: 10, renovaEm: renova))
        h.registrar(conta: "a", LeituraDeUso(em: agora, uso: 20, renovaEm: renova))
        #expect(h.leituras(conta: "a").count == 1)
    }

    @Test func historicoSubstitui() {
        var h = HistoricoDeUso()
        let s = serie([1, 2])
        h.substituir(conta: "a", por: s)
        #expect(h.leituras(conta: "a") == s)
        #expect(h.leituras(conta: "b").isEmpty)
    }

    // MARK: - VigiaDePrevisao

    @Test func vigiaAvisaUmaVezPorJanela() {
        var v = VigiaDePrevisao()
        let renova = agora.addingTimeInterval(minutos(90))
        func p(_ m: Double, renova: Date = renova) -> PrevisaoDeFim {
            PrevisaoDeFim(acabaEm: agora.addingTimeInterval(minutos(m)), renovaEm: renova)
        }
        #expect(v.avaliar(conta: "a", previsao: p(30), agora: agora) == nil)
        #expect(v.avaliar(conta: "a", previsao: p(19), agora: agora) != nil)
        #expect(v.avaliar(conta: "a", previsao: p(18), agora: agora) == nil)
        #expect(v.avaliar(conta: "a", previsao: p(3), agora: agora) != nil)
        let nova = renova.addingTimeInterval(5 * 3600)
        #expect(v.avaliar(conta: "a", previsao: p(10, renova: nova), agora: agora) != nil)
        #expect(v.avaliar(conta: "a", previsao: nil, agora: agora) == nil)
    }

    // MARK: - Texto

    private func sugestao(destino: String?, produto: Produto = .claude) -> SugestaoDeTroca {
        SugestaoDeTroca(
            contaEmUso: "c", nomeEmUso: "Casa", uso: 70, janela: "5 h", destino: destino.map { _ in "o" },
            nomeDestino: destino, usoDestino: destino == nil ? nil : 12, janelaDestino: destino == nil ? nil : "5 h",
            produto: produto,
            previsao: PrevisaoDeFim(
                acabaEm: agora.addingTimeInterval(minutos(10)), renovaEm: agora.addingTimeInterval(minutos(40))))
    }

    @Test func textoDoCartaoComPrevisao() {
        let s = sugestao(destino: "Outra")
        #expect(
            s.texto(fuso: sp)
                == "No ritmo atual, a cota de Casa acaba às 21:40 (renova às 22:10). A conta Outra tem 12% (5 h).")
        #expect(s.titulo == "A cota vai acabar")
        #expect(sugestao(destino: nil).texto(fuso: sp).hasSuffix(" Nenhuma outra conta tem folga agora."))
        #expect(sugestao(destino: nil, produto: .codex).texto(fuso: sp).hasPrefix("Codex · No ritmo atual"))
    }

    @Test func tituloSemPrevisao() {
        var s = sugestao(destino: nil)
        s.previsao = nil
        #expect(s.titulo == "Cota perto do limite")
        #expect(s.texto(fuso: sp) == "Conta Casa está em 70% (5 h). Nenhuma outra conta tem folga agora.")
    }

    @Test func linhaDiscreta() {
        let p = PrevisaoDeFim(
            acabaEm: agora.addingTimeInterval(minutos(10)), renovaEm: agora.addingTimeInterval(minutos(40)))
        #expect(textoDaPrevisaoNaLinha(p, fuso: sp) == "acaba ~21:40 no ritmo atual")
    }

    // MARK: - serieForcada e sugestaoPorPrevisao

    @Test func serieForcadaLe() {
        let s = serieForcada("60,64", agora: agora)
        #expect(s?.count == 2)
        #expect(s?[0].em == agora.addingTimeInterval(-60))
        #expect(s?[1].em == agora)
        #expect(s?[1].uso == 64)
        #expect(s?[1].renovaEm == agora.addingTimeInterval(minutos(90)))
        #expect(serieForcada("x", agora: agora) == nil)
    }

    @Test func sugestaoPorPrevisaoUsaAtivaEDestino() {
        func linha(_ id: String, ativa: Bool, cinco: Double?, produto: Produto = .claude) -> LinhaDeConta {
            LinhaDeConta(
                id: id, nome: id.capitalized, ativa: ativa, podeTrocar: !ativa, cincoHoras: "", semana: "", leitura: "",
                semLeitura: false, usoCincoHoras: cinco, usoSemana: 10, produto: produto)
        }
        let p = PrevisaoDeFim(acabaEm: agora, renovaEm: agora.addingTimeInterval(60))
        let linhas = [linha("casa", ativa: true, cinco: 70), linha("outra", ativa: false, cinco: 12)]
        let s = sugestaoPorPrevisao(linhas, previsao: p, produto: .claude)
        #expect(s?.contaEmUso == "casa")
        #expect(s?.uso == 70)
        #expect(s?.janela == "5 h")
        #expect(s?.destino == "outra")
        #expect(s?.previsao == p)
        #expect(sugestaoPorPrevisao(linhas, previsao: p, produto: .codex) == nil)
        // A série pode vir de leituras anteriores: a ativa sem a 5 h na leitura de agora ainda recebe o cartão.
        #expect(sugestaoPorPrevisao([linha("casa", ativa: true, cinco: nil)], previsao: p, produto: .claude)?.uso == 0)
    }
}
