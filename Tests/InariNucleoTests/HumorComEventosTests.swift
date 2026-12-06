import Foundation
import Testing

@testable import InariNucleo

/// Arte v1.8 (INA-F92): eventos do app, arrasto e sono à noite no humor.
@Suite struct HumorComEventosTests {
    private let agora = Date(timeIntervalSince1970: 1_800_000_000)

    private func calendarioFixo() -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return c
    }

    private func instante(hora: Int) -> Date {
        let c = calendarioFixo()
        return c.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: hora, minute: 0))!
    }

    @Test func sessaoTravadaTemCenaPropria() {
        var h = HumorDaRaposinha()
        h.avisoChegou(.sessaoTravada, em: agora)
        #expect(h.reacao == .sessaoTravada)
        h.avisoChegou(.turnoFalhou, em: agora)
        #expect(h.reacao == .assustada)
    }

    @Test func cotaPassandoDos90TocaUmaVez() {
        var h = HumorDaRaposinha()
        h.cotaMudou(perto: true)
        #expect(h.reacao == .cotaAcabando)
        h.animacaoTerminou()
        #expect(h.reacao == .triste)
        h.cotaMudou(perto: true)
        #expect(h.reacao == .triste)
    }

    @Test func eventosDoAppTocamASuaCena() {
        let casos: [(String, (inout HumorDaRaposinha) -> Void, Reacao)] = [
            ("cotaAcabou", { $0.cotaAcabou(em: agora) }, .cotaAcabou),
            ("cotaRenovou", { $0.cotaRenovou(em: agora) }, .cotaRenovou),
            ("perguntaChegou", { $0.perguntaChegou(em: agora) }, .perguntaNova),
            ("perguntaRespondida", { $0.perguntaRespondida(em: agora) }, .perguntaRespondida),
            ("reuniaoComecou", { $0.reuniaoComecou(em: agora) }, .shh),
            ("donaEntregou", { $0.donaEntregou(em: agora) }, .entregandoPresente),
            ("prIntegrado", { $0.prIntegrado(em: agora) }, .prMergeado),
            ("ciFalhou", { $0.ciFalhou(em: agora) }, .testesFalharam),
        ]
        for (nome, evento, esperada) in casos {
            var h = HumorDaRaposinha()
            evento(&h)
            #expect(h.reacao == esperada, "\(nome)")
            h.animacaoTerminou()
            #expect(h.reacao == .repouso, "\(nome)")
        }
    }

    @Test func arrastoEPouso() {
        var h = HumorDaRaposinha()
        h.arrastoComecou(em: agora)
        #expect(h.reacao == .sendoArrastada)
        h.arrastoTerminou(em: agora)
        #expect(h.reacao == .pousando)
        h.animacaoTerminou()
        #expect(h.reacao == .repouso)
    }

    /// Dormindo ela já está quieta: a reunião não guarda um "shh" para tocar quando ela acordar.
    @Test func reuniaoDormindoNaoGuardaShh() {
        var h = HumorDaRaposinha()
        h.calendario = calendarioFixo()
        let dia = instante(hora: 15)
        h.tempoPassou(em: dia)
        h.tempoPassou(em: dia.addingTimeInterval(HumorDaRaposinha.tempoParaDormir + 1))
        h.animacaoTerminou()
        let antes = h.reacao
        h.reuniaoComecou(em: dia.addingTimeInterval(HumorDaRaposinha.tempoParaDormir + 2))
        #expect(h.reacao == antes)
        #expect(h.reacao != .acordar)
    }

    @Test func arrastarDormindoAcordaSemAnimacao() {
        var h = HumorDaRaposinha()
        h.calendario = calendarioFixo()
        let dia = instante(hora: 15)
        h.tempoPassou(em: dia)
        h.tempoPassou(em: dia.addingTimeInterval(HumorDaRaposinha.tempoParaDormir + 1))
        #expect(h.reacao == .bocejo)
        h.arrastoComecou(em: dia)
        #expect(h.reacao == .sendoArrastada)
        h.arrastoTerminou(em: dia)
        #expect(h.reacao == .pousando)
        h.animacaoTerminou()
        #expect(h.reacao == .repouso)
    }

    @Test func boaNoiteSoANoite() {
        var h = HumorDaRaposinha()
        h.calendario = calendarioFixo()
        let noite = instante(hora: 23)
        h.tempoPassou(em: noite)
        h.tempoPassou(em: noite.addingTimeInterval(HumorDaRaposinha.tempoParaDormir + 1))
        #expect(h.reacao == .boaNoite)
        #expect(h.pecasNaTela().isEmpty)

        var d = HumorDaRaposinha()
        d.calendario = calendarioFixo()
        let dia = instante(hora: 15)
        d.tempoPassou(em: dia)
        d.tempoPassou(em: dia.addingTimeInterval(HumorDaRaposinha.tempoParaDormir + 1))
        #expect(d.reacao == .bocejo)
    }
}
