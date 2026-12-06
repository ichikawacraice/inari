import Foundation
import Testing
@testable import InariNucleo

@Suite struct AgendaTests {
    private let sp = TimeZone(identifier: "America/Sao_Paulo")!
    private let idValido = "local_12345678-1234-1234-1234-123456789abc"

    /// Data fixa no horário de São Paulo.
    private func data(_ ano: Int, _ mes: Int, _ dia: Int, _ hora: Int, _ minuto: Int = 0, _ segundo: Int = 0) -> Date {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = sp
        return c.date(from: DateComponents(year: ano, month: mes, day: dia, hour: hora, minute: minuto, second: segundo))!
    }

    private func pedido(
        _ texto: String = "faça isso", em alvo: Date, destino: DestinoDoPedido? = nil
    ) -> PedidoAgendado {
        PedidoAgendado(
            texto: texto, destino: destino ?? .sessao(sessaoDoApp: idValido, titulo: "Minha sessão"),
            quando: .hora(alvo), criadoEm: data(2026, 12, 4, 23))
    }

    private let agora = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func agendarOrdenaPorAlvo() throws {
        var a = Agenda()
        let tarde = pedido("b", em: agora.addingTimeInterval(7200))
        let cedo = pedido("a", em: agora.addingTimeInterval(3600))
        try a.agendar(tarde, agora: agora)
        try a.agendar(cedo, agora: agora)
        #expect(a.pedidos.map(\.texto) == ["a", "b"])
    }

    @Test func recusaTextoVazio() {
        var a = Agenda()
        #expect(throws: RecusaDoAgendamento.textoVazio) {
            try a.agendar(pedido("  \n ", em: agora.addingTimeInterval(60)), agora: agora)
        }
        #expect(a.pedidos.isEmpty)
    }

    @Test func recusaTextoLongo() {
        var a = Agenda()
        let longo = String(repeating: "a", count: Agenda.limiteDeTexto + 1)
        #expect(throws: RecusaDoAgendamento.textoLongo) {
            try a.agendar(pedido(longo, em: agora.addingTimeInterval(60)), agora: agora)
        }
    }

    @Test func recusaHoraPassada() {
        var a = Agenda()
        #expect(throws: RecusaDoAgendamento.horaPassada) {
            try a.agendar(pedido(em: agora), agora: agora)
        }
    }

    @Test func recusaSessaoInvalida() {
        var a = Agenda()
        let p = pedido(em: agora.addingTimeInterval(60), destino: .sessao(sessaoDoApp: "x/../y", titulo: "t"))
        #expect(throws: RecusaDoAgendamento.destinoInvalido) { try a.agendar(p, agora: agora) }
    }

    @Test func recusaPastaRelativa() {
        var a = Agenda()
        let p = pedido(em: agora.addingTimeInterval(60), destino: .novaSessao(pasta: "Developer/inari"))
        #expect(throws: RecusaDoAgendamento.destinoInvalido) { try a.agendar(p, agora: agora) }
    }

    @Test func cancelarTira() throws {
        var a = Agenda()
        let p = pedido(em: agora.addingTimeInterval(60))
        try a.agendar(p, agora: agora)
        let primeiro = a.cancelar(p.id)
        #expect(primeiro)
        #expect(a.pedidos.isEmpty)
        let segundo = a.cancelar(p.id)
        #expect(!segundo)
    }

    @Test func naoVenceAntesDaHora() throws {
        var a = Agenda()
        try a.agendar(pedido(em: agora.addingTimeInterval(60)), agora: agora)
        let nada = a.vencidos(agora: agora.addingTimeInterval(59))
        #expect(nada.isEmpty)
        #expect(a.pedidos.count == 1)
    }

    @Test func desfazerVencimentoDevolveOPedido() throws {
        var a = Agenda()
        let alvo = agora.addingTimeInterval(60)
        try a.agendar(pedido(em: alvo), agora: agora)
        let original = a.pedidos
        let v = a.vencidos(agora: alvo)
        #expect(a.pedidos.isEmpty && a.emEnvio.count == 1)
        a.desfazerVencimento(v.map(\.pedido))
        #expect(a.pedidos == original)
        #expect(a.emEnvio.isEmpty)
        #expect(a.pedidos[0].tentativas == 0)
    }

    @Test func venceNaHoraESaiDaLista() throws {
        var a = Agenda()
        let alvo = agora.addingTimeInterval(60)
        try a.agendar(pedido(em: alvo), agora: agora)
        let v = a.vencidos(agora: alvo)
        #expect(v.count == 1)
        #expect(v[0].atraso == 0 && !v[0].perdido)
        #expect(a.pedidos.isEmpty)
        let denovo = a.vencidos(agora: alvo)
        #expect(denovo.isEmpty)
    }

    @Test func vencidoComAtrasoDiz() throws {
        var a = Agenda()
        let alvo = data(2026, 12, 5, 2)
        try a.agendar(pedido(em: alvo), agora: data(2026, 12, 4, 23))
        let agoraAcordou = data(2026, 12, 5, 8)
        let v = a.vencidos(agora: agoraAcordou)
        #expect(v[0].atraso == 6 * 3600)
        #expect(!v[0].perdido)
        let texto = textoDoVencimento(v[0], resultado: .enviou, agora: agoraAcordou, fuso: sp)
        #expect(texto.contains("6 h de atraso"))
        #expect(texto == "Pedido agendado enviado a Minha sessão, com 6 h de atraso (o Mac dormia ou o Inari estava fechado).")
    }

    @Test func textoSemAtrasoEDuracoes() {
        let p = pedido(em: agora)
        let curto = Vencimento(pedido: p, atraso: 120, perdido: false)
        #expect(textoDoVencimento(curto, resultado: .enviou, agora: agora, fuso: sp) == "Pedido agendado enviado a Minha sessão.")
        let min25 = Vencimento(pedido: p, atraso: 25 * 60 + 30, perdido: false)
        #expect(textoDoVencimento(min25, resultado: .enviou, agora: agora, fuso: sp).contains("com 25 min de atraso"))
        let h3 = Vencimento(pedido: p, atraso: 3 * 3600 + 20 * 60 + 59, perdido: false)
        #expect(textoDoVencimento(h3, resultado: .enviou, agora: agora, fuso: sp).contains("com 3 h 20 min de atraso"))
        let h5 = Vencimento(pedido: p, atraso: 5 * 3600, perdido: false)
        #expect(textoDoVencimento(h5, resultado: .enviou, agora: agora, fuso: sp).contains("com 5 h de atraso"))
    }

    /// Atraso por retentativa (operador digitando) não culpa o Mac dormindo.
    @Test func atrasoDeRetentativaNaoCulpaOSono() {
        var p = pedido(em: agora)
        p.tentativas = 2
        let v = Vencimento(pedido: p, atraso: 3 * 60, perdido: false)
        #expect(textoDoVencimento(v, resultado: .enviou, agora: agora, fuso: sp)
            == "Pedido agendado enviado a Minha sessão, com 3 min de atraso.")
    }

    @Test func vencidoHaMaisDe12hViraPerdido() throws {
        var a = Agenda()
        let alvo = data(2026, 12, 5, 2)
        try a.agendar(pedido(em: alvo), agora: data(2026, 12, 4, 23))
        let depois = data(2026, 12, 5, 14, 1)
        let v = a.vencidos(agora: depois)
        #expect(v[0].perdido)
        let texto = textoDoVencimento(v[0], resultado: nil, agora: depois, fuso: sp)
        #expect(texto.contains("não foi enviado"))
        #expect(texto == "Pedido para Minha sessão das 02:00 não foi enviado: passou da hora há mais de 12 h.")
        // Outro dia: dia da semana na frente (5/12/2026 é sábado).
        let outroDia = data(2026, 12, 6, 10)
        #expect(textoDoVencimento(v[0], resultado: nil, agora: outroDia, fuso: sp).contains("das sáb 02:00"))
    }

    @Test func textosDeFalha() {
        let p = pedido(em: agora, destino: .novaSessao(pasta: "/Users/x/Developer/inari"))
        let v = Vencimento(pedido: p, atraso: 0, perdido: false)
        func t(_ r: ResultadoDoEnvio) -> String { textoDoVencimento(v, resultado: r, agora: agora, fuso: sp) }
        #expect(t(.semPermissao) == "Sem permissão de Acessibilidade: o pedido para sessão nova em inari não foi enviado.")
        #expect(t(.naoAchou) == "Não consegui enviar o pedido para sessão nova em inari (não achei a tela).")
        #expect(t(.rascunho) == "Não consegui enviar o pedido para sessão nova em inari (havia rascunho no campo).")
        #expect(t(.ocupado) == "Não consegui enviar o pedido para sessão nova em inari (você estava digitando).")
        #expect(t(.sessaoInvalida) == "Não consegui enviar o pedido para sessão nova em inari (sessão inválida).")
    }

    @Test func devolverTentaDeNovoAte5() throws {
        var a = Agenda()
        let alvo = agora.addingTimeInterval(60)
        try a.agendar(pedido(em: alvo), agora: agora)
        var t = alvo
        for i in 1...4 {
            let v = a.vencidos(agora: t)
            #expect(v.count == 1)
            let voltou = a.devolver(v[0].pedido, agora: t)
            #expect(voltou)
            #expect(a.pedidos[0].tentativas == i)
            let cedo = a.vencidos(agora: t.addingTimeInterval(30))
            #expect(cedo.isEmpty)
            t = t.addingTimeInterval(60)
        }
        let ultimo = a.vencidos(agora: t)
        #expect(ultimo.count == 1)
        #expect(ultimo[0].atraso == t.timeIntervalSince(alvo))
        let voltou = a.devolver(ultimo[0].pedido, agora: t)
        #expect(!voltou)
        #expect(a.pedidos.isEmpty)
    }

    @Test func cotaEsgotadaEsperaARenovacao() {
        let r = data(2026, 12, 5, 2)
        let alvo = alvoDaCotaRenovar(
            cincoHoras: Janela(uso: 100, renovaEm: r), semana: Janela(uso: 40, renovaEm: data(2026, 12, 11, 15)),
            agora: data(2026, 12, 4, 23))
        #expect(alvo == data(2026, 12, 5, 2, 1))
    }

    @Test func cotaDuasEsgotadasEsperaAMaisTardia() {
        let alvo = alvoDaCotaRenovar(
            cincoHoras: Janela(uso: 100, renovaEm: data(2026, 12, 5, 2)),
            semana: Janela(uso: 100, renovaEm: data(2026, 12, 11, 15)), agora: data(2026, 12, 4, 23))
        #expect(alvo == data(2026, 12, 11, 15, 1))
    }

    @Test func cotaSemEsgotarUsaACincoHoras() {
        let alvo = alvoDaCotaRenovar(
            cincoHoras: Janela(uso: 30, renovaEm: data(2026, 12, 5, 2)),
            semana: Janela(uso: 40, renovaEm: data(2026, 12, 11, 15)), agora: data(2026, 12, 4, 23))
        #expect(alvo == data(2026, 12, 5, 2, 1))
        let semCinco = alvoDaCotaRenovar(
            cincoHoras: nil, semana: Janela(uso: 40, renovaEm: data(2026, 12, 11, 15)), agora: data(2026, 12, 4, 23))
        #expect(semCinco == data(2026, 12, 11, 15, 1))
    }

    @Test func cotaSemRenovacaoEhNil() {
        let h = data(2026, 12, 4, 23)
        #expect(alvoDaCotaRenovar(cincoHoras: nil, semana: nil, agora: h) == nil)
        #expect(alvoDaCotaRenovar(cincoHoras: Janela(uso: 100), semana: Janela(uso: 10), agora: h) == nil)
        #expect(alvoDaCotaRenovar(cincoHoras: Janela(uso: 10, renovaEm: h.addingTimeInterval(-5)), semana: nil, agora: h) == nil)
    }

    @Test func nomeDoDestino() {
        #expect(DestinoDoPedido.sessao(sessaoDoApp: idValido, titulo: "Oi").nome == "Oi")
        #expect(DestinoDoPedido.novaSessao(pasta: "/a/b/inari").nome == "sessão nova em inari")
        #expect(QuandoDoPedido.cotaRenovar(agora).alvo == agora)
    }

    @Test func idaEVoltaNoDisco() throws {
        var a = Agenda()
        let alvo = data(2026, 12, 5, 2)
        var p = pedido(em: alvo)
        p.tentativas = 2
        p.proximaTentativa = alvo.addingTimeInterval(60)
        try a.agendar(p, agora: data(2026, 12, 4, 23))
        try a.agendar(pedido("nova", em: alvo.addingTimeInterval(10), destino: .novaSessao(pasta: "/tmp/p")), agora: data(2026, 12, 4, 23))
        let dados = a.codificar()
        #expect(Agenda.decodificar(dados) == a)

        let json = """
        {"pedidos":[{"id":"\(UUID().uuidString)","texto":"x","destino":{"novaSessao":{"pasta":"/tmp/p"}},\
        "quando":{"hora":{"_0":"2026-12-05T05:00:00Z"}},"criadoEm":"2026-12-05T01:00:00Z"}]}
        """
        let lida = Agenda.decodificar(Data(json.utf8))
        #expect(lida?.pedidos.count == 1)
        #expect(lida?.pedidos[0].tentativas == 0)
        #expect(lida?.pedidos[0].proximaTentativa == nil)
        #expect(Agenda.decodificar(Data("lixo".utf8)) == nil)
    }

    // MARK: - Rodada de revisão

    @Test func semConfirmacaoTexto() {
        let v = Vencimento(pedido: pedido(em: agora), atraso: 0, perdido: false)
        #expect(textoDoVencimento(v, resultado: .semConfirmacao, agora: agora, fuso: sp)
            == "Enviei o pedido para Minha sessão, mas não consegui confirmar: confira a sessão.")
    }

    @Test func semanaEsgotadaSemHoraEhNil() {
        let h = data(2026, 12, 4, 23)
        #expect(alvoDaCotaRenovar(
            cincoHoras: Janela(uso: 30, renovaEm: data(2026, 12, 5, 2)), semana: Janela(uso: 100), agora: h) == nil)
    }

    @Test func esgotadaComRenovacaoPassadaEhNil() {
        let h = data(2026, 12, 4, 23)
        #expect(alvoDaCotaRenovar(
            cincoHoras: Janela(uso: 100, renovaEm: h.addingTimeInterval(-60)),
            semana: Janela(uso: 10, renovaEm: data(2026, 12, 11, 15)), agora: h) == nil)
    }

    @Test func vencidoFicaEmEnvioAteConcluir() throws {
        var a = Agenda()
        let alvo = agora.addingTimeInterval(60)
        let p = pedido(em: alvo)
        try a.agendar(p, agora: agora)
        let v = a.vencidos(agora: alvo)
        #expect(v.count == 1)
        #expect(a.emEnvio == [p])
        a.concluirEnvio(p.id)
        #expect(a.emEnvio.isEmpty)
    }

    @Test func devolverTiraDeEmEnvio() throws {
        var a = Agenda()
        let alvo = agora.addingTimeInterval(60)
        try a.agendar(pedido(em: alvo), agora: agora)
        let v = a.vencidos(agora: alvo)
        _ = a.devolver(v[0].pedido, agora: alvo)
        #expect(a.emEnvio.isEmpty)
    }

    @Test func perdidoNaoFicaEmEnvio() throws {
        var a = Agenda()
        let alvo = agora.addingTimeInterval(60)
        try a.agendar(pedido(em: alvo), agora: agora)
        let v = a.vencidos(agora: alvo.addingTimeInterval(13 * 3600))
        #expect(v[0].perdido)
        #expect(a.emEnvio.isEmpty)
    }

    @Test func recuperarAoAbrirViraAvisoSemReenviar() throws {
        var a = Agenda()
        let alvo = agora.addingTimeInterval(60)
        try a.agendar(pedido(em: alvo), agora: agora)
        _ = a.vencidos(agora: alvo)
        var b = try #require(Agenda.decodificar(a.codificar()))
        b.recuperarAoAbrir()
        #expect(b.pedidos.isEmpty)
        #expect(b.emEnvio.isEmpty)
        #expect(b.avisos.count == 1)
        #expect(b.avisos[0].texto
            == "Não sei se o pedido para Minha sessão saiu: o Inari fechou no meio do envio. Confira a sessão.")
        #expect(!b.avisos[0].enviado)
        #expect(b.vencidos(agora: alvo.addingTimeInterval(86_400)).isEmpty)
    }

    @Test func avisosVaoAoDisco() throws {
        var a = Agenda()
        a.avisar("oi", enviado: true)
        a.avisar("tchau", enviado: false)
        let b = try #require(Agenda.decodificar(a.codificar()))
        #expect(b.avisos.map(\.texto) == ["oi", "tchau"])
        #expect(b.avisos.map(\.enviado) == [true, false])
        var c = b
        c.dispensar(b.avisos[0].id)
        #expect(c.avisos.map(\.texto) == ["tchau"])
    }

    @Test func formatoAntigoSemAvisosContinuaLendo() throws {
        let a = try #require(Agenda.decodificar(Data("{\"pedidos\":[]}".utf8)))
        #expect(a.avisos.isEmpty && a.emEnvio.isEmpty)
    }

    @Test func pastaComBarraNoFimENormalizada() throws {
        var a = Agenda()
        try a.agendar(pedido(em: agora.addingTimeInterval(60), destino: .novaSessao(pasta: "/Users/x/inari/")), agora: agora)
        #expect(a.pedidos[0].destino == .novaSessao(pasta: "/Users/x/inari"))
    }
}
