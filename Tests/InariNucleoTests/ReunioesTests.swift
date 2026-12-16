import Foundation
import Testing
@testable import InariNucleo

@Suite struct ReunioesTests {
    private let t0 = Date(timeIntervalSince1970: 1_000_000)

    private func evento(_ id: String = "a", inicio: TimeInterval, duracao: TimeInterval = 1800) -> EventoDoCalendario {
        EventoDoCalendario(id: id, titulo: id, inicio: t0.addingTimeInterval(inicio), fim: t0.addingTimeInterval(inicio + duracao))
    }

    @Test(arguments: [
        ([nil, "Entrar: https://meet.google.com/abc-defg-hij.", nil], "https://meet.google.com/abc-defg-hij"),
        (["https://empresa.zoom.us/j/123456?pwd=xyz", "https://meet.google.com/aaa-bbbb-ccc"], "https://empresa.zoom.us/j/123456?pwd=xyz"),
        ([nil, nil, "meet.google.com/xyz-abcd-efg"], "https://meet.google.com/xyz-abcd-efg"),
        (["<https://teams.microsoft.com/l/meetup-join/19%3ameeting_x%40thread.v2/0?context=%7b%7d>"], "https://teams.microsoft.com/l/meetup-join/19%3ameeting_x%40thread.v2/0?context=%7b%7d"),
    ] as [([String?], String)])
    func achaOLink(textos: [String?], esperado: String) {
        #expect(linkDeReuniao(em: textos)?.absoluteString == esperado)
    }

    @Test func semLinkConhecidoDaNil() {
        #expect(linkDeReuniao(em: ["https://exemplo.com/reuniao", "Sala 3", nil]) == nil)
    }

    @Test func avisaDezEUmMinutoUmaVezCada() {
        var v = VigiaDeReunioes()
        let e = [evento(inicio: 900)]
        #expect(v.vencidos(e, agora: t0).isEmpty)
        #expect(v.vencidos(e, agora: t0.addingTimeInterval(300)).map(\.minutos) == [10])
        #expect(v.vencidos(e, agora: t0.addingTimeInterval(310)).isEmpty)
        #expect(v.vencidos(e, agora: t0.addingTimeInterval(840)).map(\.minutos) == [1])
        #expect(v.vencidos(e, agora: t0.addingTimeInterval(900)).isEmpty)
    }

    @Test func atrasadoAvisaSoOMarcoMaisPertoComOsMinutosQueFaltam() {
        var v = VigiaDeReunioes()
        let e = [evento(inicio: 30)]
        #expect(v.vencidos(e, agora: t0).map(\.minutos) == [1])
        #expect(v.vencidos(e, agora: t0.addingTimeInterval(10)).isEmpty)
        var tarde = VigiaDeReunioes()
        #expect(tarde.vencidos([evento(inicio: 170)], agora: t0).map(\.minutos) == [3])
        #expect(tarde.vencidos([evento(inicio: 170)], agora: t0.addingTimeInterval(115)).map(\.minutos) == [1])
    }

    @Test func emCursoPegaOUltimoQueComecou() {
        let e = [evento("a", inicio: -600, duracao: 3600), evento("b", inicio: -60, duracao: 600), evento("c", inicio: 60)]
        #expect(eventoEmCurso(e, agora: t0)?.id == "b")
        #expect(eventoEmCurso([evento(inicio: -600, duracao: 600)], agora: t0) == nil)
    }
}
