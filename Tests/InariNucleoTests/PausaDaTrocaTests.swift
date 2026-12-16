import Foundation
import Testing
@testable import InariNucleo

@Suite struct PausaDaTrocaTests {
    private let inicio = Date(timeIntervalSince1970: 1_800_000_000)

    private func linhas(cinco: Double, ativa: String = "casa", produto: Produto = .claude) -> [LinhaDeConta] {
        [
            LinhaDeConta(
                id: ativa, nome: ativa.capitalized, ativa: true, podeTrocar: false, cincoHoras: "", semana: "",
                leitura: "", semLeitura: false, usoCincoHoras: cinco, usoSemana: 10, produto: produto),
            LinhaDeConta(
                id: "folga", nome: "Folga", ativa: false, podeTrocar: true, cincoHoras: "", semana: "", leitura: "", semLeitura: false,
                usoCincoHoras: 5, usoSemana: 5, produto: produto),
        ]
    }

    private func sugestao(conta: String = "casa", uso: Double, produto: Produto = .claude) -> SugestaoDeTroca {
        SugestaoDeTroca(
            contaEmUso: conta, nomeEmUso: conta.capitalized, uso: uso, janela: "5 h", destino: "folga",
            nomeDestino: "Folga", usoDestino: 5, janelaDestino: "5 h", produto: produto)
    }

    private func minutos(_ m: Double) -> Date { inicio.addingTimeInterval(m * 60) }

    /// Dispensada a 88 %: um gatilho novo (previsão, reabrir o app) não traz o cartão aos 59 min a 97 %.
    @Test func naoVoltaAntesDeUmaHoraAbaixoDe98() {
        var pausa = PausaDaTroca()
        pausa.dispensar(sugestao(uso: 88), agora: inicio)
        let s = pausa.filtrar(
            sugestao(uso: 97), produto: .claude, linhas: linhas(cinco: 97), limite: 85, previsao: nil,
            agora: minutos(59))
        #expect(s == nil)
    }

    /// Aos 61 min o cartão volta mesmo sem gatilho novo (a vigia já disparou e está desarmada).
    @Test func voltaDepoisDeUmaHora() {
        var pausa = PausaDaTroca()
        pausa.dispensar(sugestao(uso: 88), agora: inicio)
        let s = pausa.filtrar(
            nil, produto: .claude, linhas: linhas(cinco: 90), limite: 85, previsao: nil, agora: minutos(61))
        #expect(s?.contaEmUso == "casa")
        #expect(s?.destino == "folga")
        #expect(s?.uso == 90)
        // Volta uma vez: a pausa acabou e não segura mais nada.
        #expect(pausa.filtrar(nil, produto: .claude, linhas: linhas(cinco: 90), limite: 85, previsao: nil, agora: minutos(62)) == nil)
    }

    /// Passou da hora e a conta caiu abaixo do limite: a pausa some, nada aparece.
    @Test func depoisDeUmaHoraAbaixoDoLimiteNaoInventaCartao() {
        var pausa = PausaDaTroca()
        pausa.dispensar(sugestao(uso: 88), agora: inicio)
        #expect(pausa.filtrar(nil, produto: .claude, linhas: linhas(cinco: 40), limite: 85, previsao: nil, agora: minutos(61)) == nil)
    }

    /// Chegou a 98 % aos 10 min: a pausa quebra e o cartão volta.
    @Test func voltaAntesDeUmaHoraEm98() {
        var pausa = PausaDaTroca()
        pausa.dispensar(sugestao(uso: 88), agora: inicio)
        let s = pausa.filtrar(
            nil, produto: .claude, linhas: linhas(cinco: 98), limite: 85, previsao: nil, agora: minutos(10))
        #expect(s?.uso == 98)
    }

    /// A previsão ainda de pé quando a pausa acaba volta como previsão.
    @Test func voltaComoPrevisaoSeAindaVaiAcabar() {
        var pausa = PausaDaTroca()
        pausa.dispensar(sugestao(uso: 70), agora: inicio)
        let previsao = PrevisaoDeFim(acabaEm: minutos(70), renovaEm: minutos(120))
        let s = pausa.filtrar(
            nil, produto: .claude, linhas: linhas(cinco: 70), limite: 85, previsao: previsao, agora: minutos(61))
        #expect(s?.previsao == previsao)
    }

    @Test func trocaDeContaZeraAPausa() {
        var pausa = PausaDaTroca()
        pausa.dispensar(sugestao(uso: 88), agora: inicio)
        let nova = sugestao(conta: "outra", uso: 90)
        let s = pausa.filtrar(
            nova, produto: .claude, linhas: linhas(cinco: 90, ativa: "outra"), limite: 85, previsao: nil,
            agora: minutos(5))
        #expect(s == nova)
    }

    @Test func pausaEPorProduto() {
        var pausa = PausaDaTroca()
        pausa.dispensar(sugestao(uso: 88), agora: inicio)
        let codex = sugestao(uso: 90, produto: .codex)
        let s = pausa.filtrar(
            codex, produto: .codex, linhas: linhas(cinco: 90, produto: .codex), limite: 85, previsao: nil,
            agora: minutos(5))
        #expect(s == codex)
    }

    /// Reabrir o app não esquece a recusa.
    @Test func pausaSobreviveACodificacao() throws {
        var pausa = PausaDaTroca()
        pausa.dispensar(sugestao(uso: 88), agora: inicio)
        var lida = try JSONDecoder().decode(PausaDaTroca.self, from: JSONEncoder().encode(pausa))
        #expect(lida == pausa)
        #expect(lida.filtrar(sugestao(uso: 90), produto: .claude, linhas: linhas(cinco: 90), limite: 85, previsao: nil, agora: minutos(5)) == nil)
    }

    /// Cota esgotada e nenhuma conta com folga: o "Agora não" segura até renovar ou surgir folga, não 1 h, nem os 98 %.
    @Test func esgotadaSemFolgaSóVoltaQuandoRenovaOuSurgeFolga() {
        func cheias(_ uso: Double, folga: Double = 100) -> [LinhaDeConta] {
            var l = linhas(cinco: uso, produto: .codex)
            l[1].usoCincoHoras = folga
            l[1].usoSemana = folga
            return l
        }
        var semFolga = sugestao(uso: 100, produto: .codex)
        semFolga.destino = nil
        var pausa = PausaDaTroca()
        pausa.dispensar(semFolga, agora: inicio)
        #expect(pausa.filtrar(semFolga, produto: .codex, linhas: cheias(100), limite: 85, previsao: nil, agora: minutos(1)) == nil)
        #expect(pausa.filtrar(semFolga, produto: .codex, linhas: cheias(100), limite: 85, previsao: nil, agora: minutos(180)) == nil)
        let comFolga = pausa.filtrar(nil, produto: .codex, linhas: cheias(100, folga: 5), limite: 85, previsao: nil, agora: minutos(200))
        #expect(comFolga?.destino == "folga")
    }

    /// Esgotada com destino: os 98 % não quebram na hora; volta depois de 1 h.
    @Test func esgotadaComDestinoVoltaSóDepoisDeUmaHora() {
        var pausa = PausaDaTroca()
        pausa.dispensar(sugestao(uso: 100), agora: inicio)
        #expect(pausa.filtrar(sugestao(uso: 100), produto: .claude, linhas: linhas(cinco: 100), limite: 85, previsao: nil, agora: minutos(5)) == nil)
        #expect(pausa.filtrar(nil, produto: .claude, linhas: linhas(cinco: 100), limite: 85, previsao: nil, agora: minutos(61))?.destino == "folga")
    }
}
