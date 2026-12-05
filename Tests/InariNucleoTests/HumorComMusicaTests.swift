import Foundation
import Testing

@testable import InariNucleo

@Suite struct HumorComMusicaTests {
    private let agora = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func musicaPoeOFoneEDanca() {
        var h = HumorDaRaposinha()
        h.musicaMudou(dancando: true)
        #expect(h.reacao == .dancarComMusica)
        #expect(h.pecasVisiveis.contains(.fone))
        #expect(h.efeito?.efeito == .notas)
    }

    @Test func fimDaVoltaRecomecaComNotas() {
        var h = HumorDaRaposinha()
        h.musicaMudou(dancando: true)
        let anterior = h.toque
        let numero = h.efeito?.numero ?? 0
        h.animacaoTerminou()
        #expect(h.reacao == .dancarComMusica)
        #expect(h.toque != anterior)
        #expect(h.efeito?.numero == numero + 1)
    }

    @Test func pararTiraOFone() {
        var h = HumorDaRaposinha()
        h.musicaMudou(dancando: true)
        h.musicaMudou(dancando: false)
        #expect(h.reacao == .repouso)
        #expect(!h.pecasVisiveis.contains(.fone))
    }

    @Test func pendenciaVenceAMusica() {
        var h = HumorDaRaposinha()
        h.musicaMudou(dancando: true)
        h.pendenciasMudaram(para: 1)
        #expect(h.reacao == .ouvindo)
        h.pendenciasMudaram(para: 0)
        #expect(h.reacao == .dancarComMusica)
    }

    @Test func musicaVenceDigitando() {
        var h = HumorDaRaposinha()
        h.sinal(.pedidoEnviado(sessao: "s1"), em: agora)
        #expect(h.reacao == .digitando)
        h.musicaMudou(dancando: true)
        #expect(h.reacao == .dancarComMusica)
    }

    @Test func lookComFoneDeGatinhoFica() {
        var h = HumorDaRaposinha()
        h.vestirLook(LookDoDia(acessorio: .foneDeGatinho, ate: agora.addingTimeInterval(3600)))
        h.musicaMudou(dancando: true)
        #expect(h.pecasVisiveis.contains(.foneDeGatinho))
        #expect(!h.pecasVisiveis.contains(.fone))
    }

    @Test func fonteDaDancaComMusica() {
        #expect(Reacao.dancarComMusica.fontes.first == FonteDeReacao(sequencia: "dancinha", duracaoAlvo: 12.8))
    }

    @Test func reacaoDeUmaVezContinuaDeFoneEVoltaDancando() {
        var h = HumorDaRaposinha()
        h.musicaMudou(dancando: true)
        h.clique(em: agora)
        #expect(h.reacao != .dancarComMusica)
        #expect(h.pecasVisiveis.contains(.fone))
        h.animacaoTerminou()
        #expect(h.reacao == .dancarComMusica)
    }

    @Test func dormindoAMusicaAcordaEDepoisDanca() {
        var h = HumorDaRaposinha()
        h.tempoPassou(em: agora)
        h.tempoPassou(em: agora.addingTimeInterval(HumorDaRaposinha.tempoParaDormir + 1))
        #expect(h.pecasVisiveis == [.gorro])
        h.musicaMudou(dancando: true)
        #expect(h.reacao == .acordar)
        h.animacaoTerminou()
        #expect(h.reacao == .dancarComMusica)
        #expect(h.pecasVisiveis.contains(.fone))
    }

    @Test func trocarChapeuNaoTemPecas() {
        var h = HumorDaRaposinha()
        h.musicaMudou(dancando: true)
        h.contaTrocou(em: agora)
        #expect(h.pecasVisiveis.isEmpty)
    }
}
