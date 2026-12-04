import Foundation
import Testing

@testable import InariNucleo

private let fuso = TimeZone(identifier: "America/Sao_Paulo")!

private func data(_ dia: Int, _ hora: Int, _ minuto: Int = 0, _ segundo: Int = 0, mes: Int = 12) -> Date {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = fuso
    return c.date(
        from: DateComponents(
            timeZone: fuso, year: 2026, month: mes, day: dia, hour: hora, minute: minuto, second: segundo))!
}

private func agenda(_ agora: Date, _ ajuste: (inout ConfigDeLembretes) -> Void = { _ in }, segundos: TimeInterval? = nil)
    -> AgendaDeLembretes
{
    var config = ConfigDeLembretes()
    ajuste(&config)
    return AgendaDeLembretes(agora: agora, config: config, fuso: fuso, segundos: segundos)
}

@Suite struct AgendaDeLembretesTests {
    // qua 02/12, qui 03/12, sex 04/12, sáb 05/12, dom 06/12, seg 07/12
    @Test func dentroDoHorarioSomaOIntervalo() {
        let a = agenda(data(2, 10))
        #expect(a.proximo(.agua) == data(2, 11))
        #expect(a.proximo(.alongar) == data(2, 10, 50))
    }

    @Test func depoisDoHorarioVaiParaOProximoDia() {
        let a = agenda(data(2, 18, 30))
        #expect(a.proximo(.agua) == data(3, 10))
    }

    @Test func sextaAnoiteVaiParaSegunda() {
        let a = agenda(data(4, 18, 30))
        #expect(a.proximo(.agua) == data(7, 10))
    }

    @Test func sabadoVaiParaSegunda() {
        let a = agenda(data(5, 12))
        #expect(a.proximo(.agua) == data(7, 10))
        #expect(a.proximo(.alongar) == data(7, 9, 50))
    }

    @Test func madrugadaEsperaOInicio() {
        let a = agenda(data(2, 3))
        #expect(a.proximo(.agua) == data(2, 10))
    }

    @Test func vencidosNaOrdemDoVencimentoEUmaVezSo() {
        var a = agenda(data(2, 10))
        #expect(a.vencidos(agora: data(2, 11)) == [.alongar, .agua])
        #expect(a.vencidos(agora: data(2, 11, 5)) == [])
    }

    @Test func naTelaMantemOVencimentoAntigoEsumeDoDespertar() {
        var a = agenda(data(2, 10))
        _ = a.vencidos(agora: data(2, 11))
        #expect(a.proximo(.agua) == data(2, 11))
        #expect(a.proximoDespertar() == nil)
    }

    @Test func confirmarReagendaAPartirDeAgora() {
        var a = agenda(data(2, 10))
        _ = a.vencidos(agora: data(2, 11))
        a.confirmar(.agua, agora: data(2, 11, 5))
        #expect(a.proximo(.agua) == data(2, 12, 5))
    }

    @Test func adiarEmpurraDezMinutosEVoltaAVencer() {
        var a = agenda(data(2, 10))
        _ = a.vencidos(agora: data(2, 11))
        a.adiar(.agua, agora: data(2, 11, 5))
        #expect(a.proximo(.agua) == data(2, 11, 15))
        #expect(a.vencidos(agora: data(2, 11, 15)) == [.agua])
    }

    @Test func mudarComConfigIgualRespeitaOAdiamento() {
        var a = agenda(data(2, 10))
        #expect(a.vencidos(agora: data(2, 11)) == [.alongar, .agua])
        a.adiar(.agua, agora: data(2, 11, 30))
        a.mudar(ConfigDeLembretes())
        #expect(a.proximo(.agua) == data(2, 11, 40))
        #expect(a.vencidos(agora: data(2, 11, 35)).isEmpty)
        #expect(a.vencidos(agora: data(2, 11, 40)) == [.agua])
    }

    @Test func confirmarLimpaOAdiamento() {
        var a = agenda(data(2, 10))
        a.adiar(.agua, agora: data(2, 11, 30))
        a.confirmar(.agua, agora: data(2, 11, 31))
        a.mudar(ConfigDeLembretes())
        #expect(a.proximo(.agua) == data(2, 12, 31))
    }

    @Test func adiarForaDoHorarioContaDezMinutos() {
        var a = agenda(data(2, 10))
        _ = a.vencidos(agora: data(2, 11))
        a.adiar(.agua, agora: data(2, 22))
        #expect(a.proximo(.agua) == data(2, 22, 10))
    }

    @Test func macDormiuDevolveCadaTipoUmaVez() {
        var a = agenda(data(2, 10))
        #expect(a.vencidos(agora: data(2, 15)) == [.alongar, .agua])
        #expect(a.vencidos(agora: data(2, 15, 1)) == [])
    }

    @Test func tipoDesligadoNuncaVemENaoDespertaAgenda() {
        var a = agenda(data(2, 10)) { $0.alongar = false }
        #expect(a.vencidos(agora: data(2, 15)) == [.agua])
        a.confirmar(.agua, agora: data(2, 15))
        #expect(a.proximoDespertar() == data(2, 16))
    }

    @Test func proximoDespertarEOMenorDosLigados() {
        let a = agenda(data(2, 10))
        #expect(a.proximoDespertar() == data(2, 10, 50))
    }

    @Test func segundosIgnoramHorarioEDias() {
        var a = agenda(data(5, 3), segundos: 30)
        #expect(a.proximo(.agua) == data(5, 3, 0, 30))
        a.confirmar(.agua, agora: data(5, 3, 1))
        #expect(a.proximo(.agua) == data(5, 3, 1, 30))
    }

    @Test func diasEHorarioPersonalizados() {
        let a = agenda(data(5, 11, 50)) {
            $0.minutosAgua = 30
            $0.inicio = 8
            $0.fim = 12
            $0.dias = [1, 7]
        }
        #expect(a.proximo(.agua) == data(6, 8, 30))
    }

    @Test func semDiaNuncaDispara() {
        var a = agenda(data(2, 10)) { $0.dias = [] }
        #expect(a.proximo(.agua) == nil)
        #expect(a.proximo(.alongar) == nil)
        #expect(a.proximoDespertar() == nil)
        #expect(a.vencidos(agora: data(30, 23)) == [])
    }

    @Test func mudarRefazOProximoAPartirDaBase() {
        var a = agenda(data(2, 10))
        var nova = ConfigDeLembretes()
        nova.minutosAgua = 90
        a.mudar(nova)
        #expect(a.proximo(.agua) == data(2, 11, 30))
    }

    @Test func mudarNaoReDisparaOQueJaEstaNaTela() {
        var a = agenda(data(2, 10))
        _ = a.vencidos(agora: data(2, 11))
        var nova = ConfigDeLembretes()
        nova.minutosAgua = 30
        a.mudar(nova)
        #expect(a.vencidos(agora: data(2, 11, 1)) == [])
    }

    @Test func configInvalidaNaoTravaNemDisparaForaDaJanela() {
        // fim antes do início e intervalo 0: normaliza (fim = início + 1 h, intervalo 15)
        var a = agenda(data(2, 10)) {
            $0.minutosAgua = 0
            $0.inicio = 19
            $0.fim = 9
        }
        #expect(a.proximo(.agua) == data(2, 19, 15))
        #expect(a.vencidos(agora: data(2, 19, 15)) == [.agua])
    }

    @Test func intervaloMaiorQueAJanelaFicaDentroDela() {
        // início 18, fim 19, intervalo 180: nunca vence fora do horário
        let a = agenda(data(2, 18, 10)) {
            $0.minutosAgua = 180
            $0.inicio = 18
            $0.fim = 19
        }
        let p = a.proximo(.agua)!
        var c = Calendar(identifier: .gregorian)
        c.timeZone = fuso
        let hora = c.component(.hour, from: p)
        #expect(hora == 18)
    }
}

@Suite struct ConfigDeLembretesTests {
    @Test func normalizadaPrendeIntervaloEHoras() {
        var c = ConfigDeLembretes()
        c.minutosAgua = 0
        c.minutosAlongar = 999
        c.inicio = 19
        c.fim = 9
        let n = c.normalizada()
        #expect(n.minutosAgua == 15)
        #expect(n.minutosAlongar == 180)
        #expect(n.inicio == 19)
        #expect(n.fim == 20)
    }

    @Test func normalizadaPrendeHorasNosLimites() {
        var c = ConfigDeLembretes()
        c.inicio = 30
        c.fim = 40
        let n = c.normalizada()
        #expect(n.inicio == 23)
        #expect(n.fim == 24)
        c.inicio = -3
        c.fim = 0
        let m = c.normalizada()
        #expect(m.inicio == 0)
        #expect(m.fim == 1)
    }

    @Test func resumoDoHorario() {
        var c = ConfigDeLembretes()
        #expect(c.resumoDoHorario == "Só entre 09:00 e 19:00, seg a sex")
        c.dias = [2, 4, 6]
        #expect(c.resumoDoHorario == "Só entre 09:00 e 19:00, seg, qua e sex")
        c.dias = [1, 2, 3, 4, 5, 6, 7]
        #expect(c.resumoDoHorario == "Só entre 09:00 e 19:00, todos os dias")
        c.dias = []
        #expect(c.resumoDoHorario == "Só entre 09:00 e 19:00, nenhum dia")
    }

    @Test func ligadosEMinutos() {
        var c = ConfigDeLembretes()
        c.alongar = false
        #expect(c.ligados == [.agua])
        #expect(c.minutos(.agua) == 60)
        #expect(c.minutos(.alongar) == 50)
    }

    @Test func jsonAntigoSemChavesCaiNosPadroes() throws {
        let c = try JSONDecoder().decode(ConfigDeLembretes.self, from: Data("{\"minutosAgua\":45}".utf8))
        #expect(c.minutosAgua == 45)
        #expect(c.minutosAlongar == 50)
        #expect(c.dias == [2, 3, 4, 5, 6])
        #expect(c.agua && c.alongar)
    }

    @Test func textosDosTipos() {
        #expect(TipoDeLembrete.agua.titulo == "Hora da água")
        #expect(TipoDeLembrete.alongar.titulo == "Hora de levantar e alongar")
        #expect(TipoDeLembrete.agua.resumo(minutos: 60) == "faz 60 min desde o último copo")
        #expect(TipoDeLembrete.alongar.resumo(minutos: 50) == "faz 50 min sentado")
        #expect(TipoDeLembrete.agua.confirmar == "Bebi")
        #expect(TipoDeLembrete.alongar.confirmar == "Alonguei")
    }
}
