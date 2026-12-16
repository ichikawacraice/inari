import Foundation
import Testing

@testable import InariNucleo

private let fuso = TimeZone(identifier: "America/Sao_Paulo")!

private func data(_ dia: Int, _ hora: Int, _ minuto: Int = 0) -> Date {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = fuso
    return c.date(from: DateComponents(timeZone: fuso, year: 2026, month: 12, day: dia, hour: hora, minute: minuto))!
}

private let agora = data(15, 10)  // ter 15/12, 10:00

private func ler(_ frase: String) -> Result<LembreteInterpretado, RecusaDoLembrete> {
    interpretarLembrete(frase, agora: agora, fuso: fuso)
}

@Suite struct LembreteRapidoTests {
    @Test(arguments: [
        ("15h ligar pro João", data(15, 15), "ligar pro João"),
        ("15:30 reunião", data(15, 15, 30), "reunião"),
        ("15h30 café", data(15, 15, 30), "café"),
        ("às 9h dentista", data(16, 9), "dentista"),
        ("em 20 min tirar o bolo", data(15, 10, 20), "tirar o bolo"),
        ("em 2h buscar", data(15, 12), "buscar"),
        ("amanhã 9h pagar boleto", data(16, 9), "pagar boleto"),
        ("Amanha 15h - feira", data(16, 15), "feira"),
        ("in 10 min call mom", data(15, 10, 10), "call mom"),
        ("in 1 hour stretch", data(15, 11), "stretch"),
        ("3pm call", data(15, 15), "call"),
        ("at 9:30 am standup", data(16, 9, 30), "standup"),
        ("tomorrow 12am x", data(16, 0), "x"),
        ("12pm lunch", data(15, 12), "lunch"),
    ])
    func entende(frase: String, hora: Date, texto: String) {
        #expect(ler(frase) == .success(LembreteInterpretado(hora: hora, texto: texto)))
    }

    @Test func horaPassadaHojeViraAmanha() {
        #expect(ler("9h pagar") == .success(LembreteInterpretado(hora: data(16, 9), texto: "pagar")))
        #expect(ler("10h agora") == .success(LembreteInterpretado(hora: data(16, 10), texto: "agora")))
    }

    @Test(arguments: ["ligar pro João", "ligar 15h", "9 pagar", "25h x", "15:75 x", "13pm x", "em min x", "em 0 min x", ""])
    func semHoraRecusa(frase: String) {
        #expect(ler(frase) == .failure(.semHora))
    }

    @Test func semTextoRecusa() {
        #expect(ler("15h") == .failure(.semTexto))
        #expect(ler("em 5 min  ") == .failure(.semTexto))
    }

    @Test func agendaGuardaLembraEAdia() throws {
        var a = Agenda()
        let l = LembreteRapido(texto: "bolo", hora: data(15, 10, 20))
        a.lembrar(l)
        #expect(a.lembretesVencidos(agora: data(15, 10, 19)).isEmpty)
        #expect(a.lembretesVencidos(agora: data(15, 10, 20)).map(\.id) == [l.id])
        #expect(a.lembretesVencidos(agora: data(15, 10, 21)).isEmpty)  // já na tela: uma vez só
        a.adiarLembrete(l.id, agora: data(15, 10, 30))
        #expect(a.lembretes.first?.hora == data(15, 10, 40))
        #expect(a.lembretes.first?.naTela == false)
        let relida = try #require(Agenda.decodificar(a.codificar()))
        #expect(relida.lembretes == a.lembretes)
        a.concluirLembrete(l.id)
        #expect(a.lembretes.isEmpty)
    }
}
