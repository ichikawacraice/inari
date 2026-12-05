import Foundation
import Testing
@testable import InariNucleo

@Suite struct LinhaDoTempoDaAgendaTests {
    private let sp = TimeZone(identifier: "America/Sao_Paulo")!

    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = sp
        return c
    }

    private func data(_ ano: Int, _ mes: Int, _ dia: Int, _ hora: Int, _ minuto: Int = 0, _ segundo: Int = 0) -> Date {
        cal.date(from: DateComponents(year: ano, month: mes, day: dia, hour: hora, minute: minuto, second: segundo))!
    }

    private func pedido(em alvo: Date) -> PedidoAgendado {
        PedidoAgendado(
            texto: "x", destino: .novaSessao(pasta: "/tmp"), quando: .hora(alvo), criadoEm: data(2026, 12, 1, 8))
    }

    private var agora: Date { data(2026, 12, 3, 11, 58) }

    private func linhas(_ ps: [PedidoAgendado], cota: Date? = nil) -> [LinhaDaAgenda] {
        linhasDaAgenda(ps, renovacaoDaCota: cota, agora: agora, calendario: cal)
    }

    @Test func vaziaSemNada() {
        #expect(linhas([]).isEmpty)
    }

    @Test func hojeEAmanha() {
        let p1 = pedido(em: data(2026, 12, 3, 14))
        let p2 = pedido(em: data(2026, 12, 3, 18))
        let p3 = pedido(em: data(2026, 12, 4, 9))
        #expect(linhas([p3, p2, p1]) == [.dia(.hoje), .pedido(p1), .pedido(p2), .dia(.amanha), .pedido(p3)])
    }

    @Test func marcoEntraNaOrdem() {
        let p1 = pedido(em: data(2026, 12, 3, 14, 5))
        let p2 = pedido(em: data(2026, 12, 3, 18, 30))
        let cota = data(2026, 12, 3, 14, 5)
        #expect(linhas([p1, p2], cota: cota) == [.dia(.hoje), .marcoDaCota(cota), .pedido(p1), .pedido(p2)])
    }

    @Test func marcoDepoisDoUltimo() {
        let p1 = pedido(em: data(2026, 12, 3, 14))
        let cota = data(2026, 12, 3, 20)
        #expect(linhas([p1], cota: cota) == [.dia(.hoje), .pedido(p1), .marcoDaCota(cota)])
    }

    @Test func marcoPassadoNaoEntra() {
        let p1 = pedido(em: data(2026, 12, 3, 14))
        #expect(linhas([p1], cota: data(2026, 12, 3, 9)) == [.dia(.hoje), .pedido(p1)])
        #expect(linhas([], cota: data(2026, 12, 3, 9)).isEmpty)
    }

    @Test func marcoSozinhoAbreComHoje() {
        let cota = data(2026, 12, 3, 20)
        #expect(linhas([], cota: cota) == [.dia(.hoje), .marcoDaCota(cota)])
    }

    @Test func marcoEmDiaFuturoGanhaCabecalhoDele() {
        let cota = data(2026, 12, 4, 2)
        #expect(linhas([], cota: cota) == [.dia(.hoje), .dia(.amanha), .marcoDaCota(cota)])
    }

    @Test func diaDepoisDeAmanha() {
        let p = pedido(em: data(2026, 12, 5, 10))
        #expect(linhas([p]) == [.dia(.hoje), .dia(.outro(data(2026, 12, 5, 0))), .pedido(p)])
    }

    @Test func soAmanhaAindaAbreComHoje() {
        let p = pedido(em: data(2026, 12, 4, 10))
        #expect(linhas([p]) == [.dia(.hoje), .dia(.amanha), .pedido(p)])
    }

    @Test func pedidoAtrasadoDeHojeFicaEmHoje() {
        let p = pedido(em: data(2026, 12, 3, 8))
        #expect(linhas([p]) == [.dia(.hoje), .pedido(p)])
    }

    @Test func pedidoAtrasadoDeOntemFicaEmHoje() {
        let p = pedido(em: data(2026, 12, 2, 23))
        let q = pedido(em: data(2026, 12, 3, 15))
        #expect(linhas([q, p]) == [.dia(.hoje), .pedido(p), .pedido(q)])
    }

    @Test func idsDasLinhas() {
        let p = pedido(em: data(2026, 12, 3, 14))
        let d = data(2026, 12, 5, 0)
        #expect(LinhaDaAgenda.dia(.hoje).id == "dia:hoje")
        #expect(LinhaDaAgenda.dia(.amanha).id == "dia:amanha")
        #expect(LinhaDaAgenda.dia(.outro(d)).id == "dia:" + String(Int(d.timeIntervalSince1970)))
        #expect(LinhaDaAgenda.marcoDaCota(d).id == "cota")
        #expect(LinhaDaAgenda.pedido(p).id == p.id.uuidString)
    }

    @Test func atalhosAsOnzeECinquentaEOito() {
        #expect(
            atalhosDeHora(agora: data(2026, 12, 3, 11, 58), calendario: cal) == [
                .emUmaHora(data(2026, 12, 3, 13, 0)), .hojeAs22(data(2026, 12, 3, 22)),
                .amanhaAs9(data(2026, 12, 4, 9)),
            ])
    }

    @Test func atalhosAsVinteEUmETrinta() {
        #expect(
            atalhosDeHora(agora: data(2026, 12, 3, 21, 30), calendario: cal) == [
                .emUmaHora(data(2026, 12, 3, 22, 30)), .amanhaAs9(data(2026, 12, 4, 9)),
            ])
    }

    @Test func emUmaHoraArredondaParaCimaZerandoSegundos() {
        let a = atalhosDeHora(agora: data(2026, 12, 3, 10, 0, 1), calendario: cal)
        #expect(a.first == .emUmaHora(data(2026, 12, 3, 11, 5)))
        let b = atalhosDeHora(agora: data(2026, 12, 3, 10, 0, 0), calendario: cal)
        #expect(b.first == .emUmaHora(data(2026, 12, 3, 11, 0)))
        let c = atalhosDeHora(agora: data(2026, 12, 3, 10, 2, 30), calendario: cal)
        #expect(c.first == .emUmaHora(data(2026, 12, 3, 11, 5)))
    }

    @Test func hojeAs22SaiExatamenteAsVinteEUma() {
        let as21 = atalhosDeHora(agora: data(2026, 12, 3, 21, 0), calendario: cal)
        #expect(!as21.contains(.hojeAs22(data(2026, 12, 3, 22))))
        let antes = atalhosDeHora(agora: data(2026, 12, 3, 20, 59), calendario: cal)
        #expect(antes.contains(.hojeAs22(data(2026, 12, 3, 22))))
    }
}
