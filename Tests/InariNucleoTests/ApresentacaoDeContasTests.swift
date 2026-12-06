import Foundation
import Testing
@testable import InariNucleo

@Suite struct ApresentacaoDeContasTests {
    private let sp = TimeZone(identifier: "America/Sao_Paulo")!

    private func data(_ iso: String) -> Date {
        ISO8601DateFormatter().date(from: iso)!
    }

    /// 03/12/2026 (quinta) 17:22 em São Paulo.
    private var agora: Date { data("2026-12-03T20:22:00Z") }

    private func conta(_ id: String, _ nome: String? = nil, ativa: Bool = false, salva: Bool = true) -> ContaGuardada {
        ContaGuardada(id: id, nome: nome ?? String(id.prefix(8)), salva: salva, ativa: ativa)
    }

    private func cota(semanaRenova: Date?, uso: Double = 10, erro: ErroDeCota? = nil) -> Cota {
        Cota(
            cincoHoras: Janela(uso: uso, renovaEm: agora.addingTimeInterval(3600)),
            semana: Janela(uso: uso, renovaEm: semanaRenova), lidaEm: agora, erro: erro)
    }

    @Test func ordemComQuatroContasEEmpatePorNome() {
        let contas = [
            conta("d", "Delta"), conta("c", "Charlie"), conta("b", "Bravo"),
            conta("a", "Alfa", ativa: true), conta("e", "Eco"),
        ]
        let cotas = [
            "a": cota(semanaRenova: agora.addingTimeInterval(9 * 86400)),
            "b": cota(semanaRenova: agora.addingTimeInterval(3 * 86400)),
            "c": cota(semanaRenova: agora.addingTimeInterval(86400)),
            "d": cota(semanaRenova: nil),
            "e": cota(semanaRenova: agora.addingTimeInterval(-60)),
        ]
        let nomes = linhasDeConta(contas, cotas: cotas, agora: agora, fuso: sp).map(\.nome)
        #expect(nomes == ["Alfa", "Charlie", "Bravo", "Delta", "Eco"])
    }

    @Test func semCotaVaiAoFimEEmpataPeloNome() {
        let contas = [conta("z", "Zeta"), conta("b", "Bravo"), conta("a", "Alfa")]
        let cotas = ["a": cota(semanaRenova: agora.addingTimeInterval(86400))]
        let nomes = linhasDeConta(contas, cotas: cotas, agora: agora, fuso: sp).map(\.nome)
        #expect(nomes == ["Alfa", "Bravo", "Zeta"])
    }

    @Test func zeroPorCentoSaiZero() {
        let c = Cota(cincoHoras: Janela(uso: 0, renovaEm: data("2026-12-03T21:00:00Z")), semana: Janela(uso: 0), lidaEm: agora)
        let l = linhasDeConta([conta("a", "A")], cotas: ["a": c], agora: agora, fuso: sp)[0]
        #expect(l.cincoHoras == "5 h 0% · renova 18:00")
        #expect(l.semana == "Semana 0%")
    }

    @Test func semJanelaDeCincoHoras() {
        let c = Cota(cincoHoras: nil, semana: Janela(uso: 5), lidaEm: agora)
        let l = linhasDeConta([conta("a", "A")], cotas: ["a": c], agora: agora, fuso: sp)[0]
        #expect(l.cincoHoras == "5 h —")
    }

    @Test func semCotaNenhuma() {
        let l = linhasDeConta([conta("a", "A")], cotas: [:], agora: agora, fuso: sp)[0]
        #expect(l.cincoHoras == "5 h ?")
        #expect(l.semana == "Semana ?")
        #expect(l.semLeitura)
        #expect(l.leitura == "Sem leitura · nunca lida")
    }

    @Test func renovaHojeVsOutroDia() {
        let c = Cota(
            cincoHoras: Janela(uso: 11.4, renovaEm: data("2026-12-03T18:30:00Z")),
            semana: Janela(uso: 59.6, renovaEm: data("2026-12-05T04:00:00Z")), lidaEm: agora)
        let l = linhasDeConta([conta("a", "A")], cotas: ["a": c], agora: agora, fuso: sp)[0]
        #expect(l.cincoHoras == "5 h 11% · renova 15:30")
        #expect(l.semana == "Semana 60% · renova sáb 01:00")
    }

    @Test func nomeCaiParaEmailQuandoENomeDoUuid() {
        let id = "12345678-aaaa-bbbb-cccc-1234567890ab"
        let c = Cota(email: "x@y.com")
        #expect(linhasDeConta([conta(id)], cotas: [id: c], agora: agora, fuso: sp)[0].nome == "x@y.com")
        #expect(linhasDeConta([conta(id)], cotas: [:], agora: agora, fuso: sp)[0].nome == "12345678")
        #expect(linhasDeConta([conta(id, "Casa")], cotas: [id: c], agora: agora, fuso: sp)[0].nome == "Casa")
    }

    @Test func podeTrocarSoSalvaENaoAtiva() {
        let contas = [conta("a", "A", ativa: true), conta("b", "B"), conta("c", "C", salva: false)]
        let l = linhasDeConta(contas, cotas: [:], agora: agora, fuso: sp)
        #expect(l.map(\.podeTrocar) == [false, true, false])
    }

    @Test func leituraDeHojeEDeOutroDia() {
        let hoje = Cota(lidaEm: agora)
        let antes = Cota(lidaEm: data("2026-12-02T20:22:00Z"))
        let ls = linhasDeConta([conta("a", "A"), conta("b", "B")], cotas: ["a": hoje, "b": antes], agora: agora, fuso: sp)
        #expect(ls.first { $0.id == "a" }?.leitura == "Última leitura às 17:22")
        #expect(ls.first { $0.id == "b" }?.leitura == "Última leitura em 02/12 às 17:22")
        #expect(ls.allSatisfy { !$0.semLeitura })
    }

    @Test func erroDeRedeComLeituraDeDuasHorasAtras() {
        let c = Cota(lidaEm: agora.addingTimeInterval(-2 * 3600 - 59), erro: .rede)
        let l = linhasDeConta([conta("a", "A")], cotas: ["a": c], agora: agora, fuso: sp)[0]
        #expect(l.semLeitura)
        #expect(l.leitura == "Sem leitura · última há 2 h (sem rede)")
    }

    @Test func idadeEmMinutosDiasEAgora() {
        func texto(_ s: TimeInterval) -> String {
            let c = Cota(lidaEm: agora.addingTimeInterval(-s), erro: .formato)
            return linhasDeConta([conta("a", "A")], cotas: ["a": c], agora: agora, fuso: sp)[0].leitura
        }
        #expect(texto(30) == "Sem leitura · última agora (resposta desconhecida)")
        #expect(texto(5 * 60 + 10) == "Sem leitura · última há 5 min (resposta desconhecida)")
        #expect(texto(3 * 86400 + 5) == "Sem leitura · última há 3 d (resposta desconhecida)")
    }

    @Test func motivosVenceuELimite() {
        let venceu = Cota(lidaEm: agora.addingTimeInterval(-3600), erro: .venceu)
        let limite = Cota(lidaEm: agora.addingTimeInterval(-3600), erro: .limite, tentarDepois: data("2026-12-03T20:30:00Z"))
        let limiteSem = Cota(lidaEm: agora.addingTimeInterval(-3600), erro: .limite)
        let ls = linhasDeConta(
            [conta("a", "A"), conta("b", "B"), conta("c", "C")],
            cotas: ["a": venceu, "b": limite, "c": limiteSem], agora: agora, fuso: sp)
        #expect(ls[0].leitura == "Sem leitura · última há 1 h (login vencido)")
        #expect(ls[1].leitura == "Sem leitura · última há 1 h (limite da API, tenta às 17:30)")
        #expect(ls[2].leitura == "Sem leitura · última há 1 h (limite da API)")
    }

    @Test func nuncaLidaComErro() {
        let c = Cota(erro: .rede)
        let l = linhasDeConta([conta("a", "A")], cotas: ["a": c], agora: agora, fuso: sp)[0]
        #expect(l.leitura == "Sem leitura · nunca lida (sem rede)")
    }

    // MARK: vigia

    @Test func vigiaAvisaA90ENaoRepete() {
        var v = VigiaDeCotas()
        let renova = agora.addingTimeInterval(3600)
        let c = Cota(cincoHoras: Janela(uso: 92, renovaEm: renova), lidaEm: agora)
        #expect(v.avaliar(conta: "a", cota: Cota(cincoHoras: Janela(uso: 89.9, renovaEm: renova))) == nil)
        let aviso = v.avaliar(conta: "a", cota: c)
        #expect(aviso == AvisoDeCota(conta: "a", janela: "5 h", uso: 92, renovaEm: renova))
        #expect(v.avaliar(conta: "a", cota: c) == nil)
        #expect(v.avaliar(conta: "a", cota: nil) == nil)
    }

    @Test func vigiaAvisaDeNovoDepoisDeRenovar() {
        var v = VigiaDeCotas()
        let r1 = agora.addingTimeInterval(3600)
        let r2 = agora.addingTimeInterval(5 * 3600 + 3600)
        #expect(v.avaliar(conta: "a", cota: Cota(cincoHoras: Janela(uso: 95, renovaEm: r1))) != nil)
        #expect(v.avaliar(conta: "a", cota: Cota(cincoHoras: Janela(uso: 91, renovaEm: r2))) != nil)
    }

    @Test func vigiaNaoAvisaContaComErro() {
        var v = VigiaDeCotas()
        let c = Cota(cincoHoras: Janela(uso: 99, renovaEm: agora), lidaEm: agora, erro: .rede)
        #expect(v.avaliar(conta: "a", cota: c) == nil)
    }

    @Test func vigiaDaPrioridadeACincoHoras() {
        var v = VigiaDeCotas()
        let c = Cota(
            cincoHoras: Janela(uso: 91, renovaEm: agora.addingTimeInterval(60)),
            semana: Janela(uso: 95, renovaEm: agora.addingTimeInterval(86400)))
        #expect(v.avaliar(conta: "a", cota: c)?.janela == "5 h")
        #expect(v.avaliar(conta: "a", cota: c) == nil)
    }

    @Test func vigiaAvisaASemanaQuandoSoEla() {
        var v = VigiaDeCotas()
        let c = Cota(cincoHoras: Janela(uso: 10), semana: Janela(uso: 93, renovaEm: agora.addingTimeInterval(86400)))
        #expect(v.avaliar(conta: "a", cota: c)?.janela == "semana")
    }

    @Test func textoDoAviso() {
        let a = AvisoDeCota(conta: "a", janela: "5 h", uso: 92, renovaEm: data("2026-12-03T18:30:00Z"))
        #expect(InariNucleo.textoDoAviso(a, nome: "Casa", agora: agora, fuso: sp) == "Cota de 5 h da conta Casa em 92% · renova 15:30")
    }

    // MARK: confirmação

    @Test func aceitaConfirmarSoDepoisDeMeioSegundo() {
        let c = ConfirmacaoDeTroca(destino: "B", conversasEmTurno: [], abertaEm: agora)
        #expect(!c.aceitaConfirmar(agora: agora.addingTimeInterval(0.4)))
        #expect(c.aceitaConfirmar(agora: agora.addingTimeInterval(0.5)))
    }

    @Test func textoDaConfirmacao() {
        let duas = ConfirmacaoDeTroca(destino: "B", conversasEmTurno: ["Uma", "Duas"], abertaEm: agora)
        #expect(duas.texto == "O app do Claude vai fechar e abrir de novo na conta B. 2 conversas no meio de um turno serão retomadas: Uma, Duas.")
        let nenhuma = ConfirmacaoDeTroca(destino: "B", conversasEmTurno: [], abertaEm: agora)
        #expect(nenhuma.texto == "O app do Claude vai fechar e abrir de novo na conta B. Nenhuma conversa está no meio de um turno.")
        let uma = ConfirmacaoDeTroca(destino: "B", conversasEmTurno: ["Uma"], abertaEm: agora)
        #expect(uma.texto == "O app do Claude vai fechar e abrir de novo na conta B. 1 conversa no meio de um turno será retomada: Uma.")
    }
}

@Suite struct TextoDoFimDaTrocaTests {
    private func resultado(jaAtiva: Bool = false, cortadas: Int = 0) -> ResultadoDaTroca {
        let c = ConversaCortada(caminho: URL(fileURLWithPath: "/x"), titulo: "t", pasta: "p")
        return ResultadoDaTroca(conta: "a", jaAtiva: jaAtiva, copiadas: 0, removidas: 0,
                                cortadas: Array(repeating: c, count: cortadas))
    }

    @Test func semCortadas() {
        #expect(textoDoFimDaTroca(resultado(), nome: "Pessoal") == "Agora na conta Pessoal.")
    }

    @Test func umaCortadaFicaNoSingular() {
        #expect(textoDoFimDaTroca(resultado(cortadas: 1), nome: "Pessoal") == "Agora na conta Pessoal. 1 conversa retomada.")
    }

    @Test func varias() {
        #expect(textoDoFimDaTroca(resultado(cortadas: 3), nome: "Pessoal") == "Agora na conta Pessoal. 3 conversas retomadas.")
    }

    @Test func jaAtiva() {
        #expect(textoDoFimDaTroca(resultado(jaAtiva: true), nome: "Pessoal") == "Essa conta já está ativa.")
    }
}

@Suite struct BarrasDeContaTests {
    private let sp = TimeZone(identifier: "America/Sao_Paulo")!
    /// 03/12/2026 (quinta) 17:22 em São Paulo.
    private let agora = ISO8601DateFormatter().date(from: "2026-12-03T20:22:00Z")!

    private func linha(_ cota: Cota?) -> LinhaDeConta {
        let cotas = cota.map { ["a": $0] } ?? [:]
        return linhasDeConta([ContaGuardada(id: "a", nome: "A", salva: true, ativa: false)], cotas: cotas, agora: agora, fuso: sp)[0]
    }

    private func cota(cinco: Double, semana: Double = 38) -> Cota {
        Cota(
            cincoHoras: Janela(uso: cinco, renovaEm: ISO8601DateFormatter().date(from: "2026-12-03T23:40:00Z")),
            semana: Janela(uso: semana, renovaEm: ISO8601DateFormatter().date(from: "2026-12-07T15:00:00Z")),
            lidaEm: agora)
    }

    @Test func numerosDasBarras() {
        let l = linha(cota(cinco: 62))
        #expect(l.usoCincoHoras == 62)
        #expect(l.renovaCincoHoras == "20:40")
        #expect(l.usoSemana == 38)
        #expect(l.renovaSemana == "seg")
        #expect(l.cincoHorasNoLimite == false)
    }

    @Test func renovacaoDaSemanaHojeDizHoje() {
        let c = Cota(
            cincoHoras: Janela(uso: 1), semana: Janela(uso: 1, renovaEm: agora.addingTimeInterval(3600)), lidaEm: agora)
        #expect(linha(c).renovaSemana == "hoje")
    }

    @Test func limiteEmOitentaECinco() {
        #expect(linha(cota(cinco: 85)).cincoHorasNoLimite)
        #expect(!linha(cota(cinco: 84.9)).cincoHorasNoLimite)
    }

    @Test func semCotaOuComErroNaoTemNumeros() {
        for c in [nil, Cota(cincoHoras: Janela(uso: 50), semana: Janela(uso: 50), lidaEm: agora, erro: .formato)] {
            let l = linha(c)
            #expect(l.usoCincoHoras == nil)
            #expect(l.usoSemana == nil)
            #expect(l.renovaCincoHoras == nil)
            #expect(l.renovaSemana == nil)
            #expect(l.cincoHorasNoLimite == false)
        }
    }

    @Test func semJanelaDeCincoHoras() {
        let l = linha(Cota(semana: Janela(uso: 20), lidaEm: agora))
        #expect(l.usoCincoHoras == nil)
        #expect(l.usoSemana == 20)
    }
}

@Suite struct CotaDaBarraTests {
    private let sp = TimeZone(identifier: "America/Sao_Paulo")!
    private let agora = ISO8601DateFormatter().date(from: "2026-12-03T20:22:00Z")!

    private func linhas(_ cota: Cota?, ativa: Bool = true) -> [LinhaDeConta] {
        let cotas = cota.map { ["a": $0] } ?? [:]
        return linhasDeConta([ContaGuardada(id: "a", nome: "Conta A", salva: true, ativa: ativa)], cotas: cotas, agora: agora, fuso: sp)
    }

    private func cota(cinco: Double, semana: Double = 38) -> Cota {
        Cota(
            cincoHoras: Janela(uso: cinco, renovaEm: ISO8601DateFormatter().date(from: "2026-12-03T23:40:00Z")),
            semana: Janela(uso: semana, renovaEm: ISO8601DateFormatter().date(from: "2026-12-07T15:00:00Z")),
            lidaEm: agora)
    }

    @Test func ativaComLeitura() {
        let b = cotaDaBarra(linhas(cota(cinco: 61.6)), agora: agora, fuso: sp)
        #expect(b?.uso == 61.6)
        #expect(b?.texto == "62%")
        #expect(b?.noLimite == false)
        #expect(b?.dica == "Conta A\nMostrando: 5 h\n5 h 62% · renova 20:40\nSemana 38% · renova seg 12:00")
    }

    @Test func mostraASemanaQuandoElaEhAMaior() {
        let b = cotaDaBarra(linhas(cota(cinco: 5, semana: 98)), agora: agora, fuso: sp)
        #expect(b?.uso == 98)
        #expect(b?.texto == "98%")
        #expect(b?.noLimite == true)
        #expect(b?.dica.hasPrefix("Conta A\nMostrando: semana\n") == true)
    }

    @Test func vermelhoAPartirDeNoventa() {
        #expect(cotaDaBarra(linhas(cota(cinco: 90)), agora: agora, fuso: sp)?.noLimite == true)
        #expect(cotaDaBarra(linhas(cota(cinco: 10, semana: 90)), agora: agora, fuso: sp)?.noLimite == true)
        #expect(cotaDaBarra(linhas(cota(cinco: 89.9, semana: 89.9)), agora: agora, fuso: sp)?.noLimite == false)
    }

    @Test func empateMostraCincoHoras() {
        #expect(cotaDaBarra(linhas(cota(cinco: 40, semana: 40)), agora: agora, fuso: sp)?.dica.contains("Mostrando: 5 h") == true)
    }

    @Test func semJanelaDeCincoHorasMostraASemana() {
        let b = cotaDaBarra(linhas(Cota(semana: Janela(uso: 20), lidaEm: agora)), agora: agora, fuso: sp)
        #expect(b?.uso == 20)
        #expect(b?.texto == "20%")
        #expect(b?.dica.contains("Mostrando: semana") == true)
    }

    @Test func ativaSemLeitura() {
        let b = cotaDaBarra(linhas(nil), agora: agora, fuso: sp)
        #expect(b?.uso == nil)
        #expect(b?.texto == nil)
        #expect(b?.noLimite == false)
        #expect(b?.dica == "Conta A\nSem leitura ainda")
    }

    @Test func ativaComErroDeLeitura() {
        let b = cotaDaBarra(linhas(Cota(cincoHoras: Janela(uso: 90), lidaEm: agora, erro: .venceu)), agora: agora, fuso: sp)
        #expect(b?.uso == nil)
        #expect(b?.texto == nil)
        #expect(b?.noLimite == false)
    }

    /// INA-F68: a conta em uso (Ultra, sem janela de 5 h) leva 429 da API; o último uso bom continua na pílula e na linha.
    @Test func ativaSemCincoHorasComLimiteDaAPIMantemOUltimoUso() {
        let lida = agora.addingTimeInterval(-120)
        let c = Cota(
            semana: Janela(uso: 37, renovaEm: agora.addingTimeInterval(6 * 86400)), lidaEm: lida, erro: .limite)
        let ls = linhas(c)
        #expect(ls[0].usoSemana == 37)
        #expect(ls[0].usoCincoHoras == nil)
        #expect(ls[0].lidaEm == lida)
        #expect(ls[0].renovaSemana != nil)
        let b = cotaDaBarra(ls, agora: agora, fuso: sp)
        #expect(b?.uso == 37)
        #expect(b?.texto == "37%")
        #expect(b?.parada == false)
    }

    @Test func ativaSemRedeMantemOUltimoUsoEFicaParadaDepoisDeDezMinutos() {
        let c = Cota(cincoHoras: Janela(uso: 40), semana: Janela(uso: 20), lidaEm: agora.addingTimeInterval(-11 * 60), erro: .rede)
        let b = cotaDaBarra(linhas(c), agora: agora, fuso: sp)
        #expect(b?.uso == 40)
        #expect(b?.parada == true)
    }

    @Test func nenhumaAtiva() {
        let b = cotaDaBarra(linhas(cota(cinco: 50), ativa: false), agora: agora, fuso: sp)
        #expect(b?.uso == nil)
        #expect(b?.dica == "Nenhuma conta em uso")
    }

    @Test func leituraDeCincoMinutosNaoEstaParada() {
        let b = cotaDaBarra(linhas(cota(cinco: 40)), agora: agora.addingTimeInterval(5 * 60), fuso: sp)
        #expect(b?.parada == false)
        #expect(b?.texto == "40%")
    }

    @Test func leituraDeOnzeMinutosEstaParadaEDizComoVoltar() {
        let b = cotaDaBarra(linhas(cota(cinco: 40)), agora: agora.addingTimeInterval(11 * 60), fuso: sp)
        #expect(b?.parada == true)
        #expect(b?.texto == "40%")
        #expect(b?.dica.hasPrefix("Conta A\nLeitura parada desde 17:22 · abra Contas e clique em Ler cotas\nMostrando: 5 h\n") == true)
    }

    @Test func semContasNaoTemBarra() {
        #expect(cotaDaBarra([], agora: agora, fuso: sp) == nil)
    }
}

@Suite struct TextosDoAdicionarTests {
    private let agora = Date(timeIntervalSince1970: 1_800_000_000)
    private let sp = TimeZone(identifier: "America/Sao_Paulo")!

    private func resultado(conta: String = "c", igual: Bool = false, cortadas: Int = 0) -> ResultadoDoAdicionar {
        let c = ConversaCortada(caminho: URL(fileURLWithPath: "/x"), titulo: "t", pasta: "p")
        return ResultadoDoAdicionar(conta: conta, igualAAnterior: igual, voltouPara: "a",
                                    cortadas: Array(repeating: c, count: cortadas))
    }

    @Test func confirmacaoAceitaSoDepoisDeMeioSegundo() {
        let c = ConfirmacaoDeAdicionar(voltarPara: "Casa", conversasEmTurno: [], abertaEm: agora)
        #expect(!c.aceitaConfirmar(agora: agora.addingTimeInterval(0.4)))
        #expect(c.aceitaConfirmar(agora: agora.addingTimeInterval(0.5)))
    }

    @Test func textoDaConfirmacao() {
        let base = "O Claude vai fechar e abrir na tela de entrada. Entre com a outra conta em até 15 min; depois ele volta sozinho para Casa."
        let nenhuma = ConfirmacaoDeAdicionar(voltarPara: "Casa", conversasEmTurno: [], abertaEm: agora)
        #expect(nenhuma.texto == base + " Nenhuma conversa está no meio de um turno.")
        let uma = ConfirmacaoDeAdicionar(voltarPara: "Casa", conversasEmTurno: ["Uma"], abertaEm: agora)
        #expect(uma.texto == base + " 1 conversa no meio de um turno será retomada: Uma.")
        let duas = ConfirmacaoDeAdicionar(voltarPara: "Casa", conversasEmTurno: ["Uma", "Duas"], abertaEm: agora)
        #expect(duas.texto == base + " 2 conversas no meio de um turno serão retomadas: Uma, Duas.")
    }

    @Test func textoDasFases() {
        // 1_800_000_000 = 15/01/2027 08:00 UTC = 05:00 em São Paulo; prazo 15 min depois.
        let prazo = agora.addingTimeInterval(900)
        #expect(textoDaFaseDoAdicionar(.fechando, voltarPara: "Casa", fuso: sp) == "Fechando o Claude… (pode levar até 30 s)")
        #expect(textoDaFaseDoAdicionar(.esperando(prazo: prazo, abriuSozinho: true), voltarPara: "Casa", fuso: sp)
            == "Entre com a outra conta no Claude até 05:15. Depois ele volta sozinho para Casa.")
        #expect(textoDaFaseDoAdicionar(.esperando(prazo: prazo, abriuSozinho: false), voltarPara: "Casa", fuso: sp)
            == "O Claude não abriu sozinho: abra-o e entre com a outra conta até 05:15. Depois ele volta sozinho para Casa.")
        #expect(textoDaFaseDoAdicionar(.voltando, voltarPara: "Casa", fuso: sp)
            == "Guardando o login e voltando para Casa… (pode levar 1 a 2 min)")
    }

    @Test func textoDoFim() {
        #expect(textoDoFimDoAdicionar(resultado(), nomeDeAntes: "Casa") == "Conta adicionada. Agora dê um nome a ela.")
        #expect(textoDoFimDoAdicionar(resultado(cortadas: 1), nomeDeAntes: "Casa")
            == "Conta adicionada. Agora dê um nome a ela. 1 conversa retomada.")
        #expect(textoDoFimDoAdicionar(resultado(cortadas: 2), nomeDeAntes: "Casa")
            == "Conta adicionada. Agora dê um nome a ela. 2 conversas retomadas.")
        #expect(textoDoFimDoAdicionar(resultado(igual: true), nomeDeAntes: "Casa")
            == "Você entrou com a mesma conta (Casa); o login dela foi atualizado.")
    }
}

@Suite struct ApresentacaoDeContasEmInglesTests {
    private let sp = TimeZone(identifier: "America/Sao_Paulo")!
    /// 03/12/2026 (quinta) 17:22 em São Paulo.
    private let agora = Date(timeIntervalSince1970: 1_796_329_320)

    /// INA-F90: em inglês o dia vem depois do mês (6 de janeiro → 01/06), nunca `06/01`.
    @Test func dataDeOutroDiaSegueOIdioma() {
        let seisDeJaneiro = Date(timeIntervalSince1970: 1_767_701_100)  // 06/01/2026 09:05 em São Paulo
        let c = Cota(lidaEm: seisDeJaneiro)
        let conta = ContaGuardada(id: "abcdefgh", nome: "Casa", salva: true, ativa: true)
        let depois = seisDeJaneiro.addingTimeInterval(2 * 86400)
        IdiomaDoApp.$forcado.withValue(.ingles) {
            #expect(linhasDeConta([conta], cotas: ["abcdefgh": c], agora: depois, fuso: sp)[0].leitura == "Last checked on 01/06 at 09:05")
            #expect(diaDaSemanaEDiaEMes(seisDeJaneiro, fuso: sp) == "Tue, 01/06")
        }
        IdiomaDoApp.$forcado.withValue(.portugues) {
            #expect(linhasDeConta([conta], cotas: ["abcdefgh": c], agora: depois, fuso: sp)[0].leitura == "Última leitura em 06/01 às 09:05")
            #expect(diaEMes(seisDeJaneiro, fuso: sp) == "06/01")
        }
    }

    @Test func rotuloEmIngles() {
        let conta = ContaGuardada(id: "abcdefgh", nome: "Casa", salva: true, ativa: true)
        let cota = Cota(
            cincoHoras: Janela(uso: 30, renovaEm: agora.addingTimeInterval(3600)),
            semana: Janela(uso: 50, renovaEm: agora.addingTimeInterval(86400)), lidaEm: agora, erro: nil)
        IdiomaDoApp.$forcado.withValue(.ingles) {
            let l = linhasDeConta([conta], cotas: ["abcdefgh": cota], agora: agora, fuso: sp)[0]
            #expect(l.cincoHoras == "5 h 30% · resets 18:22")
            #expect(l.semana.hasPrefix("Week 50% · resets Fri "))
            #expect(l.leitura == "Last checked at 17:22")
            #expect(l.renovaSemana == "Fri")
            let sem = linhasDeConta([conta], cotas: [:], agora: agora, fuso: sp)[0]
            #expect(sem.leitura == "No reading · never read")
            #expect(sem.semana == "Week ?")
            #expect(textoDoFimDaTroca(ResultadoDaTroca(conta: "a", jaAtiva: true, copiadas: 0, removidas: 0, cortadas: []), nome: "Casa") == "That account is already active.")
        }
    }
}

@Suite struct ProdutoNasLinhasTests {
    private let sp = TimeZone(identifier: "America/Sao_Paulo")!
    private let agora = Date(timeIntervalSince1970: 1_800_000_000)

    private func cota(_ uso: Double) -> Cota {
        Cota(
            cincoHoras: Janela(uso: uso, renovaEm: agora.addingTimeInterval(3600)),
            semana: Janela(uso: 1, renovaEm: agora.addingTimeInterval(86400)), lidaEm: agora, erro: nil)
    }

    @Test func claudeVemAntesDoCodexMesmoComCodexAtivaEProdutoECopiado() {
        let contas = [
            ContaGuardada(id: "x", nome: "Xis", salva: true, ativa: true, produto: .codex),
            ContaGuardada(id: "a", nome: "Alfa", salva: true, ativa: false, produto: .claude),
        ]
        let linhas = linhasDeConta(contas, cotas: ["x": cota(10), "a": cota(10)], agora: agora, fuso: sp)
        #expect(linhas.map(\.nome) == ["Alfa", "Xis"])
        #expect(linhas.map(\.produto) == [.claude, .codex])
    }

    @Test func barraUsaSoClaudeEADicaGanhaALinhaDoCodex() throws {
        let contas = [
            ContaGuardada(id: "c", nome: "Casa", salva: true, ativa: true, produto: .claude),
            ContaGuardada(id: "x", nome: "Xis", salva: true, ativa: true, produto: .codex),
        ]
        let linhas = linhasDeConta(contas, cotas: ["c": cota(40), "x": cota(95)], agora: agora, fuso: sp)
        let b = try #require(cotaDaBarra(linhas, agora: agora, fuso: sp))
        #expect(b.uso == 40)
        #expect(b.dica.hasSuffix("\nCodex · Xis · 5 h 95%"))
    }

    @Test func semLinhaClaudeABarraEhNil() {
        let contas = [ContaGuardada(id: "x", nome: "Xis", salva: true, ativa: true, produto: .codex)]
        let linhas = linhasDeConta(contas, cotas: ["x": cota(95)], agora: agora, fuso: sp)
        #expect(cotaDaBarra(linhas, agora: agora, fuso: sp) == nil)
    }
}

/// A raposinha fica triste só com a cota da conta ativa do Claude perto do fim (INA-F78).
@Suite struct CotaPertoDoFimTests {
    private let sp = TimeZone(identifier: "America/Sao_Paulo")!
    private let agora = Date(timeIntervalSince1970: 1_800_000_000)

    private func linhas(_ cotas: [String: Cota], ativa: String = "a", produto: Produto = .claude) -> [LinhaDeConta] {
        let contas = cotas.keys.sorted().map {
            ContaGuardada(id: $0, nome: $0, salva: true, ativa: $0 == ativa, produto: produto)
        }
        return linhasDeConta(contas, cotas: cotas, agora: agora, fuso: sp)
    }

    private func cota(semana: Double, cinco: Double = 0, erro: ErroDeCota? = nil) -> Cota {
        Cota(cincoHoras: Janela(uso: cinco), semana: Janela(uso: semana), lidaEm: agora, erro: erro)
    }

    /// O caso medido em 05/12/2026: leitura com limite da API (429) e semana em 61 %.
    @Test func erroDeLeituraNaoEntristece() {
        let l = linhas(["a": cota(semana: 61, erro: .limite)])
        #expect(l[0].semLeitura)
        #expect(!cotaPertoDoFim(l))
    }

    @Test func semLeituraNenhumaNaoEntristece() {
        #expect(!cotaPertoDoFim(linhas(["a": Cota(cincoHoras: nil, semana: nil, lidaEm: nil, erro: .venceu)])))
        #expect(!cotaPertoDoFim([]))
    }

    @Test func ativaEm90Entristece() {
        #expect(cotaPertoDoFim(linhas(["a": cota(semana: 90)])))
        #expect(cotaPertoDoFim(linhas(["a": cota(semana: 10, cinco: 95)])))
        #expect(cotaPertoDoFim(linhas(["a": cota(semana: 95, erro: .limite)])))
        #expect(!cotaPertoDoFim(linhas(["a": cota(semana: 89)])))
    }

    @Test func outraContaCheiaNaoEntristece() {
        #expect(!cotaPertoDoFim(linhas(["a": cota(semana: 10), "b": cota(semana: 100)])))
    }

    @Test func codexNaoConta() {
        #expect(!cotaPertoDoFim(linhas(["a": cota(semana: 100)], produto: .codex)))
    }
}
