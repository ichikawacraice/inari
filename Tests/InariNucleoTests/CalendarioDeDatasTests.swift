import Foundation
import Testing

@testable import InariNucleo

@Suite struct CalendarioDeDatasTests {
    private func calendario() -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return c
    }

    private func dia(_ ano: Int, _ mes: Int, _ d: Int, hora: Int = 12, minuto: Int = 0) -> Date {
        calendario().date(from: DateComponents(year: ano, month: mes, day: d, hour: hora, minute: minuto))!
    }

    private let todas = Set(Acessorio.allCases)

    private func ativa(_ data: Date, disponiveis: Set<Acessorio>? = nil) -> String? {
        CalendarioDeDatas.ativa(em: data, calendario: calendario(), disponiveis: disponiveis ?? todas)?.id
    }

    @Test func pascoa() {
        let esperado: [(Int, Int, Int)] = [(2024, 3, 31), (2025, 4, 20), (2026, 4, 5), (2027, 3, 28), (2038, 4, 25)]
        for (ano, mes, d) in esperado {
            let p = CalendarioDeDatas.pascoa(ano: ano)
            #expect(p.mes == mes && p.dia == d)
        }
    }

    @Test func natalODezembroInteiro() {
        #expect(ativa(dia(2026, 12, 1, hora: 0)) == "natal")
        #expect(ativa(dia(2026, 12, 31, hora: 23, minuto: 59)) == "natal")
        #expect(ativa(dia(2026, 11, 30)) == nil)
    }

    @Test func anoNovo() {
        #expect(ativa(dia(2027, 1, 1)) == "ano-novo")
        #expect(ativa(dia(2027, 1, 7)) == "ano-novo")
        #expect(ativa(dia(2027, 1, 8)) == nil)
        #expect(ativa(dia(2027, 1, 3), disponiveis: [.chapeuDeAniversario]) == "ano-novo")
    }

    @Test func carnavalPelaPascoa() {
        #expect(ativa(dia(2027, 2, 6)) == "carnaval")
        #expect(ativa(dia(2027, 2, 10)) == "carnaval")
        #expect(ativa(dia(2027, 2, 5)) == nil)
        #expect(ativa(dia(2027, 2, 11)) == nil)
        #expect(ativa(dia(2026, 2, 14)) == "carnaval")
        #expect(ativa(dia(2026, 2, 18)) == "carnaval")
    }

    @Test func pascoaSemana() {
        #expect(ativa(dia(2027, 3, 21)) == "pascoa")
        #expect(ativa(dia(2027, 3, 28)) == "pascoa")
        #expect(ativa(dia(2027, 3, 29)) == nil)
    }

    @Test func namoradosVenceJunina() {
        #expect(ativa(dia(2027, 6, 12)) == "dia-dos-namorados")
        #expect(ativa(dia(2027, 6, 11)) == "festa-junina")
        var sem = todas
        sem.remove(.oculosDeCoracao)
        #expect(ativa(dia(2027, 6, 12), disponiveis: sem) == "festa-junina")
    }

    @Test func dataSemArteEhIgnorada() {
        var sem = todas
        sem.remove(.gorroDeNatal)
        #expect(ativa(dia(2026, 12, 10), disponiveis: sem) == nil)
    }

    @Test func halloween() {
        #expect(ativa(dia(2026, 10, 31)) == "halloween")
    }

    @Test func datasDaLojinhaMantemNatalComCalendarioHebraico() {
        var hebraico = Calendar(identifier: .hebrew)
        hebraico.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        let natal = dia(2026, 12, 25)
        let id = CalendarioDeDatas.ativa(em: natal, calendario: hebraico, disponiveis: todas)?.id
        #expect(id == "natal")
        let pascoa = CalendarioDeDatas.contem(.pascoa(de: 0, ate: 0), dia(2027, 3, 28), calendario: hebraico)
        #expect(pascoa)
    }

    // Arte v1.8 (INA-F92)

    private func vale(_ id: String, _ data: Date) -> Bool {
        let d = CalendarioDeDatas.todas.first { $0.id == id }!
        return CalendarioDeDatas.contem(d.periodo, data, calendario: calendario())
    }

    @Test func diaDasMaesEhOSegundoDomingoDeMaio() {
        #expect(vale("dia-das-maes", dia(2026, 5, 10)))
        #expect(!vale("dia-das-maes", dia(2026, 5, 3)))
        #expect(!vale("dia-das-maes", dia(2026, 5, 17)))
    }

    @Test func diaDosPaisEhOSegundoDomingoDeAgosto() {
        #expect(vale("dia-dos-pais", dia(2026, 8, 9)))
        #expect(!vale("dia-dos-pais", dia(2026, 8, 2)))
    }

    @Test func diaDoProgramadorEhODia256() {
        #expect(vale("dia-do-programador", dia(2026, 9, 13)))
        #expect(vale("dia-do-programador", dia(2028, 9, 12)))
        #expect(!vale("dia-do-programador", dia(2028, 9, 13)))
    }

    @Test func todaDataTemNomeEmIngles() {
        for data in CalendarioDeDatas.todas {
            let ingles = IdiomaDoApp.$forcado.withValue(.ingles) { data.nomeLegivel }
            #expect(ingles != data.nome || data.id == "halloween", "\(data.id)")
        }
    }

    @Test func diaUnicoVenceAsDatasLongas() {
        #expect(ativa(dia(2026, 10, 12)) == "dia-das-criancas")
        #expect(ativa(dia(2026, 4, 1)) == "dia-da-mentira")
        #expect(ativa(dia(2026, 9, 25)) == "primavera")
        #expect(ativa(dia(2026, 9, 7)) == "independencia")
    }
}
