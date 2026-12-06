import Foundation
import Testing

@testable import InariNucleo

@Suite struct HumorComRoteiroTests {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    /// Começa o roteiro `id` do catálogo; false se o humor ignorou.
    private func iniciar(_ h: inout HumorDaRaposinha, _ id: String) -> Bool {
        h.roteiro(CatalogoDeRoteiros.todos.first { $0.id == id }!)
    }

    @Test func roteiroTocaAsBatidasEmOrdem() {
        var h = HumorDaRaposinha()
        #expect(iniciar(&h, "ideia"))
        #expect(h.emRoteiro)
        #expect(h.reacao == .cena)
        #expect(h.cena == .olhar(.cimaDireita, segundos: 0.8))
        h.animacaoTerminou()
        #expect(h.efeito?.efeito == .lampada)
        #expect(h.cena == .pausa(1.6))
        h.animacaoTerminou()
        #expect(h.reacao == .piscada)
        #expect(h.cena == nil)
        h.animacaoTerminou()
        #expect(h.reacao == .repouso)
        #expect(!h.emRoteiro)
    }

    @Test func roteiroSoComecaEmRepouso() {
        var h = HumorDaRaposinha()
        h.pendenciasMudaram(para: 1)
        #expect(!iniciar(&h, "ideia"))
        #expect(h.reacao == .ouvindo)
        #expect(!h.emRoteiro)
        #expect(h.efeito == nil)
    }

    @Test func roteiroNaoComecaEmOutroRoteiro() {
        var h = HumorDaRaposinha()
        #expect(iniciar(&h, "ideia"))
        #expect(!iniciar(&h, "passeio"))
        #expect(h.cena == .olhar(.cimaDireita, segundos: 0.8))
    }

    @Test func eventoInterrompeRoteiroETiraAcessorioDaCena() {
        var h = HumorDaRaposinha()
        h.vestirLook(LookDoDia(acessorio: .oculos, ate: base.addingTimeInterval(3600)))
        #expect(iniciar(&h, "musica"))
        #expect(h.reacao == .ouvirMusica)
        #expect(h.pecasVisiveis == [.oculos, .fone])
        h.sinal(.pedidoEnviado(sessao: "a"), em: base)
        #expect(h.reacao == .digitando)
        #expect(h.pecasVisiveis == [.oculos])
        #expect(!h.emRoteiro)
        h.animacaoTerminou()
        #expect(h.reacao == .digitando)
    }

    @Test func cliqueInterrompeRoteiro() {
        var h = HumorDaRaposinha()
        #expect(iniciar(&h, "passeio"))
        #expect(h.cena != nil)
        h.clique(em: base)
        #expect(Reacao.gestosDeCarinho.contains(h.reacao))
        #expect(h.cena == nil)
        #expect(!h.emRoteiro)
    }

    @Test func cenasSeguidasMudamOToque() {
        var h = HumorDaRaposinha()
        #expect(iniciar(&h, "passeio"))
        let primeiro = h.toque
        h.animacaoTerminou()
        #expect(h.reacao == .cena)
        #expect(h.toque != primeiro)
    }

    @Test func trocaPendenteSoMudaNaBatida() {
        var h = HumorDaRaposinha()
        h.vestirLook(LookDoDia(acessorio: .oculos, ate: base.addingTimeInterval(3600)))
        h.proporLook(LookDoDia(acessorio: .coroa, ate: base.addingTimeInterval(7200)))
        #expect(h.pecasVisiveis == [.oculos])
        #expect(h.lookPendente != nil)
        // A troca é a primeira batida: o look muda ao começar o roteiro, e as patinhas ajeitam (pose).
        #expect(iniciar(&h, "troca-do-dia"))
        #expect(h.reacao == .trocarAcessorio)
        #expect(h.pecasVisiveis == [.coroa])
        #expect(h.lookPendente == nil)
    }

    @Test func cenaVesteSobreOLook() {
        var h = HumorDaRaposinha()
        h.vestirLook(LookDoDia(pecas: [.oculos], ate: base.addingTimeInterval(3600)))
        #expect(iniciar(&h, "rainha"))
        #expect(h.pecasVisiveis == [.oculos, .coroa])

        var g = HumorDaRaposinha()
        g.vestirLook(LookDoDia(pecas: [.gorroDeNatal, .oculos], ate: base.addingTimeInterval(3600)))
        #expect(iniciar(&g, "musica"))
        #expect(g.pecasVisiveis == [.oculos, .fone])
    }

    @Test func dormindoUsaGorro() {
        var h = HumorDaRaposinha()
        h.vestirLook(LookDoDia(acessorio: .oculos, ate: base.addingTimeInterval(3600)))
        h.tempoPassou(em: base)
        h.tempoPassou(em: base.addingTimeInterval(600))
        #expect(h.pecasVisiveis == [.gorro])
        h.sinal(.pedidoEnviado(sessao: "a"), em: base.addingTimeInterval(601))
        #expect(h.pecasVisiveis == [.oculos])
    }

    @Test func efeitoSobeONumero() {
        var h = HumorDaRaposinha()
        #expect(h.efeito == nil)
        #expect(iniciar(&h, "ideia"))
        h.animacaoTerminou()
        #expect(h.efeito?.numero == 1)
        h.animacaoTerminou()
        h.animacaoTerminou()
        #expect(iniciar(&h, "vaidosa"))
        h.animacaoTerminou()
        #expect(h.efeito?.numero == 2)
        #expect(h.efeito?.efeito == .coracao)
    }

    @Test func roteiroNaoComecaNaBirra() {
        var h = HumorDaRaposinha()
        for i in 0..<6 { h.clique(em: base.addingTimeInterval(Double(i) * 5)) }
        #expect(h.fimDaBirra != nil)
        #expect(!iniciar(&h, "ideia"))
        #expect(!h.emRoteiro)
    }

    @Test func roteiroNaoComecaDormindo() {
        var h = HumorDaRaposinha()
        h.tempoPassou(em: base)
        h.tempoPassou(em: base.addingTimeInterval(600))
        #expect(h.reacao != .repouso)
        #expect(!iniciar(&h, "ideia"))
        #expect(!h.emRoteiro)
    }

    @Test func efeitoSomeQuandoEventoInterrompe() {
        var h = HumorDaRaposinha()
        #expect(iniciar(&h, "ue"))
        #expect(h.efeito?.efeito == .exclamacao)
        h.sinal(.pedidoEnviado(sessao: "s"), em: base)
        #expect(h.efeito == nil)
    }

    @Test func efeitoSobreviveAoFimNaturalDoRoteiro() {
        var h = HumorDaRaposinha()
        #expect(iniciar(&h, "ue"))
        h.animacaoTerminou()
        #expect(!h.emRoteiro)
        #expect(h.efeito?.efeito == .exclamacao)
    }

    @Test func trocarChapeuEscondeOAcessorio() {
        var h = HumorDaRaposinha()
        h.vestirLook(LookDoDia(acessorio: .oculos, ate: base.addingTimeInterval(3600)))
        #expect(h.pecasVisiveis == [.oculos])
        h.contaTrocou(em: base)
        #expect(h.reacao == .trocarChapeu)
        #expect(h.pecasVisiveis == [])
        h.animacaoTerminou()
        #expect(h.pecasVisiveis == [.oculos])
    }

    @Test func vestirPendenteAplicaELimpa() {
        var h = HumorDaRaposinha()
        let novo = LookDoDia(acessorio: .coroa, ate: base.addingTimeInterval(3600))
        h.proporLook(novo)
        h.vestirPendente()
        #expect(h.look == novo)
        #expect(h.lookPendente == nil)
    }

    @Test func descartarPendenteTiraALookPendente() {
        var h = HumorDaRaposinha()
        let atual = LookDoDia(acessorio: .oculos, ate: base.addingTimeInterval(3600))
        h.vestirLook(atual)
        h.proporLook(LookDoDia(acessorio: .coroa, ate: base.addingTimeInterval(7200)))
        h.descartarPendente()
        #expect(h.lookPendente == nil)
        #expect(h.look == atual)
    }
}
