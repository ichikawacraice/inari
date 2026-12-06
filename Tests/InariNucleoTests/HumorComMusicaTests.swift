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
        #expect(Reacao.dancarComMusica.fontes.first == FonteDeReacao(sequencia: "ouvindo-musica", duracaoAlvo: 12.8))
        #expect(Reacao.ouvirMusica.fontes.first == FonteDeReacao(sequencia: "ouvindo-musica", duracaoAlvo: 20))
    }

    @Test func musicaNaoCompoeFoneSobreOFoneDesenhado() {
        var h = HumorDaRaposinha()
        h.vestirLook(LookDoDia(pecas: [.headsetGamer], ate: agora.addingTimeInterval(3600)))
        h.musicaMudou(dancando: true)
        #expect(h.reacao == .dancarComMusica)
        #expect(!h.pecasNaTela().contains { $0.encaixe == .ouvidos })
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

/// INA-F83: o laço `ouvindo` já traz o fone fininho desenhado; peça do encaixe ouvidos não entra por cima dele.
@Suite struct FoneDesenhadoNaArteTests {
    private let agora = Date(timeIntervalSince1970: 1_800_000_000)

    @Test(arguments: [Acessorio.fone, .foneDeGatinho])
    func ouvindoNaoCompoeFoneSobreOFoneDesenhado(_ peca: Acessorio) {
        var h = HumorDaRaposinha()
        h.vestirLook(LookDoDia(pecas: [peca, .cachecol], ate: agora.addingTimeInterval(3600)))
        h.pendenciasMudaram(para: 1)
        #expect(h.reacao == .ouvindo)
        #expect(h.pecasNaTela() == [.cachecol])
        // Quieta (modo reunião) a tela mostra o repouso, sem fone desenhado: a peça do look volta.
        #expect(h.pecasNaTela(quieta: true).contains(peca))
    }

    @Test func musicaComPendenciaMostraUmFoneSo() {
        var h = HumorDaRaposinha()
        h.musicaMudou(dancando: true)
        h.pendenciasMudaram(para: 1)
        #expect(h.reacao == .ouvindo)
        #expect(!h.pecasNaTela().contains { $0.ehFone })
    }

    @Test func soOLacoOuvindoDesenhaFone() {
        let comFone = Reacao.allCases.filter { $0.encaixesDesenhados.contains(.ouvidos) }
        #expect(Set(comFone) == [.ouvindo, .cenaOuvindo, .ouvirMusica, .dancarComMusica])
    }
}
