import Foundation
import Testing
@testable import InariNucleo

@Suite struct RetomadaPorCotaTests {
    private let sp = TimeZone(identifier: "America/Sao_Paulo")!

    /// Data fixa no horário de São Paulo.
    private func data(_ ano: Int, _ mes: Int, _ dia: Int, _ hora: Int, _ minuto: Int = 0, _ segundo: Int = 0) -> Date {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = sp
        return c.date(from: DateComponents(year: ano, month: mes, day: dia, hour: hora, minute: minuto, second: segundo))!
    }

    private func envelope(
        _ nome: String, sessao: String = "s1", app: String? = "app1", erro: String? = nil,
        texto: String? = nil, motivo: String? = nil, produto: Produto? = nil
    ) -> Envelope {
        Envelope(
            id: UUID(),
            evento: EventoDeHook(
                nome: nome, sessao: sessao, pasta: "/tmp/p", motivo: motivo, ultimaMensagem: texto, erro: erro),
            sessaoDoApp: app, produto: produto)
    }

    private func parar(_ r: inout RetomadaPorCota, sessao: String = "s1", app: String? = "app1", em: Date, texto: String? = nil) {
        _ = r.registrar(envelope("StopFailure", sessao: sessao, app: app, erro: "rate_limit", texto: texto), agora: em)
    }

    private let agora = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func registraSoRateLimitDoApp() {
        var r = RetomadaPorCota()
        let r1 = r.registrar(envelope("StopFailure", erro: "rate_limit"), agora: agora)
        #expect(r1)
        #expect(r.paradas.count == 1)
        #expect(r.paradas[0].sessao == "s1" && r.paradas[0].sessaoDoApp == "app1" && r.paradas[0].pasta == "/tmp/p")
        #expect(r.paradas[0].paradaEm == agora)

        var outra = RetomadaPorCota()
        let r2 = outra.registrar(envelope("StopFailure", erro: "server_error"), agora: agora)
        #expect(!r2)
        let r3 = outra.registrar(envelope("StopFailure", app: nil, erro: "rate_limit"), agora: agora)
        #expect(!r3)
        let r4 = outra.registrar(envelope("StopFailure", erro: "rate_limit", produto: .codex), agora: agora)
        #expect(!r4)
        #expect(outra.paradas.isEmpty)
    }

    @Test func trocaDeContaAbreContagem() {
        var r = RetomadaPorCota()
        parar(&r, em: agora)
        let r5 = r.avaliar(cotaDaContaAtiva: nil, contaTrocouEm: agora.addingTimeInterval(-10), agora: agora.addingTimeInterval(5))
        #expect(!r5)
        #expect(r.contagem == nil)
        let r6 = r.avaliar(cotaDaContaAtiva: nil, contaTrocouEm: agora, agora: agora.addingTimeInterval(5))
        #expect(!r6)

        let t = agora.addingTimeInterval(60)
        let r7 = r.avaliar(cotaDaContaAtiva: nil, contaTrocouEm: agora.addingTimeInterval(30), agora: t)
        #expect(r7)
        #expect(r.contagem?.sessoes.map(\.sessao) == ["s1"])
        #expect(r.contagem?.terminaEm == t.addingTimeInterval(30))
    }

    @Test func leituraAntigaNaoDispara() {
        func cota(lidaEm: Date, cinco: Double? = 40, semana: Double = 60, erro: ErroDeCota? = nil) -> Cota {
            Cota(cincoHoras: cinco.map { Janela(uso: $0) }, semana: Janela(uso: semana), lidaEm: lidaEm, erro: erro)
        }
        let t = agora.addingTimeInterval(120)
        var r = RetomadaPorCota()
        parar(&r, em: agora)
        let r8 = r.avaliar(cotaDaContaAtiva: cota(lidaEm: agora.addingTimeInterval(-5)), contaTrocouEm: nil, agora: t)
        #expect(!r8)
        let r9 = r.avaliar(cotaDaContaAtiva: cota(lidaEm: agora.addingTimeInterval(10), semana: 100), contaTrocouEm: nil, agora: t)
        #expect(!r9)
        let r10 = r.avaliar(cotaDaContaAtiva: cota(lidaEm: agora.addingTimeInterval(10), erro: .rede), contaTrocouEm: nil, agora: t)
        #expect(!r10)
        let r11 = r.avaliar(cotaDaContaAtiva: cota(lidaEm: agora.addingTimeInterval(10), cinco: 100), contaTrocouEm: nil, agora: t)
        #expect(!r11)
        #expect(r.contagem == nil)
        let r12 = r.avaliar(cotaDaContaAtiva: cota(lidaEm: agora.addingTimeInterval(10)), contaTrocouEm: nil, agora: t)
        #expect(r12)
        #expect(r.contagem?.sessoes.count == 1)
    }

    @Test func renovacaoDoTextoDispara() {
        var r = RetomadaPorCota()
        parar(&r, em: data(2026, 12, 4, 13), texto: "You've hit your session limit · resets 3pm (America/Sao_Paulo)")
        #expect(r.paradas[0].renovaEm == data(2026, 12, 4, 15))
        let r13 = r.avaliar(cotaDaContaAtiva: nil, contaTrocouEm: nil, agora: data(2026, 12, 4, 15, 0, 30))
        #expect(!r13)
        let r14 = r.avaliar(cotaDaContaAtiva: nil, contaTrocouEm: nil, agora: data(2026, 12, 4, 15, 1))
        #expect(r14)
        #expect(r.contagem?.sessoes.count == 1)
    }

    @Test func retomadaAMaoSaiDaContagem() {
        var r = RetomadaPorCota()
        parar(&r, sessao: "a", app: "A", em: agora)
        parar(&r, sessao: "b", app: "B", em: agora)
        _ = r.avaliar(cotaDaContaAtiva: nil, contaTrocouEm: agora.addingTimeInterval(1), agora: agora.addingTimeInterval(2))
        #expect(r.contagem?.sessoes.count == 2)
        let r15 = r.registrar(envelope("UserPromptSubmit", sessao: "a", app: "A"), agora: agora.addingTimeInterval(3))
        #expect(r15)
        #expect(r.contagem?.sessoes.map(\.sessao) == ["b"])
        #expect(r.paradas.map(\.sessao) == ["b"])
        let r16 = r.registrar(envelope("Stop", sessao: "b", app: "B"), agora: agora.addingTimeInterval(4))
        #expect(r16)
        #expect(r.contagem == nil)
        #expect(r.paradas.isEmpty)
    }

    @Test func sessionEndOtherNaoTira() {
        var r = RetomadaPorCota()
        parar(&r, em: agora)
        let r17 = r.registrar(envelope("SessionEnd", motivo: "other"), agora: agora)
        #expect(!r17)
        #expect(r.paradas.count == 1)
        let r18 = r.registrar(envelope("SessionEnd", motivo: "logout"), agora: agora)
        #expect(r18)
        #expect(r.paradas.isEmpty)
    }

    @Test func rateLimitDeSessaoNaContagemNaoMexeNela() {
        var r = RetomadaPorCota()
        parar(&r, em: agora)
        _ = r.avaliar(cotaDaContaAtiva: nil, contaTrocouEm: agora.addingTimeInterval(1), agora: agora.addingTimeInterval(2))
        let contagem = r.contagem
        parar(&r, em: agora.addingTimeInterval(5))
        #expect(r.contagem == contagem)
        #expect(r.paradas.count == 1)
        #expect(r.paradas[0].paradaEm == agora.addingTimeInterval(5))
    }

    @Test func naoMandaDuasVezes() {
        var r = RetomadaPorCota()
        parar(&r, em: agora)
        let abre = agora.addingTimeInterval(10)
        _ = r.avaliar(cotaDaContaAtiva: nil, contaTrocouEm: agora.addingTimeInterval(5), agora: abre)
        let r19 = r.concluir(agora: abre.addingTimeInterval(29))
        #expect(r19 == nil)
        #expect(r.contagem != nil)
        let enviadas = r.concluir(agora: abre.addingTimeInterval(30))
        #expect(enviadas?.map(\.sessao) == ["s1"])
        #expect(r.contagem == nil && r.paradas.isEmpty)
        let r20 = r.concluir(agora: abre.addingTimeInterval(31))
        #expect(r20 == nil)
        let r21 = r.avaliar(cotaDaContaAtiva: nil, contaTrocouEm: agora.addingTimeInterval(50), agora: abre.addingTimeInterval(60))
        #expect(!r21)
        #expect(r.contagem == nil)
    }

    @Test func cancelarTiraDaLista() {
        var r = RetomadaPorCota()
        parar(&r, em: agora)
        _ = r.avaliar(cotaDaContaAtiva: nil, contaTrocouEm: agora.addingTimeInterval(1), agora: agora.addingTimeInterval(2))
        r.cancelar()
        #expect(r.contagem == nil && r.paradas.isEmpty)
        let r22 = r.avaliar(cotaDaContaAtiva: nil, contaTrocouEm: agora.addingTimeInterval(1), agora: agora.addingTimeInterval(9))
        #expect(!r22)
    }

    @Test func paradaVencidaSai() {
        var r = RetomadaPorCota()
        parar(&r, em: agora)
        let depois = agora.addingTimeInterval(9 * 86_400)
        let r23 = r.avaliar(cotaDaContaAtiva: nil, contaTrocouEm: nil, agora: depois)
        #expect(r23)
        #expect(r.paradas.isEmpty)
    }

    @Test func horaDaRenovacaoFormatos() {
        let ref = data(2026, 12, 4, 10)
        #expect(horaDaRenovacao("resets 3pm (America/Sao_Paulo)", depoisDe: ref) == data(2026, 12, 4, 15))
        #expect(horaDaRenovacao("resets 9:30am (America/Sao_Paulo)", depoisDe: ref) == data(2026, 12, 5, 9, 30))
        #expect(horaDaRenovacao("resets 12am (America/Sao_Paulo)", depoisDe: ref) == data(2026, 12, 5, 0))
        #expect(horaDaRenovacao("resets 12pm (America/Sao_Paulo)", depoisDe: ref) == data(2026, 12, 4, 12))
        #expect(horaDaRenovacao("limit · resets Dec 9 at 9am (America/Sao_Paulo)", depoisDe: ref) == data(2026, 12, 9, 9))
        #expect(horaDaRenovacao("resets Nov 30 at 9pm (America/Sao_Paulo)", depoisDe: ref) == data(2027, 11, 30, 21))
        #expect(horaDaRenovacao("sem a palavra 3pm (America/Sao_Paulo)", depoisDe: ref) == nil)
        #expect(horaDaRenovacao("resets 3pm (Marte/Olimpo)", depoisDe: ref) == nil)
    }

    @Test func horaDaRenovacaoNaoNormalizaDiaQueNaoExiste() {
        let ref = data(2027, 1, 15, 10)
        #expect(horaDaRenovacao("resets Feb 29 at 9am (America/Sao_Paulo)", depoisDe: ref) == data(2028, 2, 29, 9))
        #expect(horaDaRenovacao("resets Feb 30 at 9am (America/Sao_Paulo)", depoisDe: ref) == nil)
    }

    private func pastaTemporaria() throws -> URL {
        let pasta = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
        return pasta
    }

    @Test func filaIlegivelDeRetomadaVaiParaOBak() throws {
        let pasta = try pastaTemporaria()
        defer { try? FileManager.default.removeItem(at: pasta) }
        let arquivo = pasta.appendingPathComponent("paradas-por-cota.json")
        let original = Data(#"{"paradas": 3}"#.utf8)
        try original.write(to: arquivo)
        try Data("antigo".utf8).write(to: pasta.appendingPathComponent("paradas-por-cota.json.bak"))
        let estado = EstadoDaRetomada.carregar(arquivo)
        #expect(estado.paradas.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: arquivo.path))
        #expect(try Data(contentsOf: pasta.appendingPathComponent("paradas-por-cota.json.bak")) == original)
    }

    @Test func filaAusenteEhVazia() throws {
        let pasta = try pastaTemporaria()
        defer { try? FileManager.default.removeItem(at: pasta) }
        let estado = EstadoDaRetomada.carregar(pasta.appendingPathComponent("paradas-por-cota.json"))
        #expect(estado == EstadoDaRetomada())
    }

    @Test func filaLidaVolta() throws {
        let pasta = try pastaTemporaria()
        defer { try? FileManager.default.removeItem(at: pasta) }
        let arquivo = pasta.appendingPathComponent("paradas-por-cota.json")
        let parada = ParadaPorCota(sessao: "s1", sessaoDoApp: "a1", pasta: "/p", paradaEm: Date(timeIntervalSince1970: 1_800_000_000))
        let estado = EstadoDaRetomada(paradas: [parada], retomadas: ["a1": Date(timeIntervalSince1970: 1_800_000_100)])
        try estado.codificar().write(to: arquivo)
        #expect(EstadoDaRetomada.carregar(arquivo) == estado)
    }

    @Test func textoDaContagem() {
        let t = agora.addingTimeInterval(30)
        func contagem(_ n: Int) -> ContagemDeRetomada {
            let p = (0..<n).map {
                ParadaPorCota(sessao: "s\($0)", sessaoDoApp: "a\($0)", pasta: "/", paradaEm: agora, renovaEm: nil)
            }
            return ContagemDeRetomada(sessoes: p, terminaEm: t)
        }
        #expect(contagem(1).texto(agora: agora) == "Retomando 1 sessão em 30 s")
        #expect(contagem(3).texto(agora: t.addingTimeInterval(-11.5)) == "Retomando 3 sessões em 12 s")
        #expect(contagem(1).segundosRestantes(agora: t.addingTimeInterval(5)) == 0)
    }

    // MARK: - Consertos da revisão

    @Test func guardaATranscricao() {
        var r = RetomadaPorCota()
        let e = Envelope(
            id: UUID(),
            evento: EventoDeHook(
                nome: "StopFailure", sessao: "s1", pasta: "/tmp/p", transcricao: "/tmp/t.jsonl", erro: "rate_limit"),
            sessaoDoApp: "app1")
        _ = r.registrar(e, agora: agora)
        #expect(r.paradas.first?.transcricao == "/tmp/t.jsonl")
    }

    @Test func transcricaoAindaParada() {
        let limite = #"{"type":"assistant","isApiErrorMessage":true,"error":"rate_limit","message":{"content":[]}}"#
        let usuario = #"{"type":"user","message":{"content":"continua"}}"#
        let lateral = #"{"type":"user","isSidechain":true,"message":{"content":"x"}}"#
        let sistema = #"{"type":"system","subtype":"stop_hook_summary"}"#
        let outroErro = #"{"type":"assistant","isApiErrorMessage":true,"error":"overloaded"}"#
        #expect(transcricaoAindaParadaPorCota([usuario, limite, sistema].joined(separator: "\n") + "\n"))
        #expect(transcricaoAindaParadaPorCota([limite, lateral, "{quebrada"].joined(separator: "\n")))
        #expect(!transcricaoAindaParadaPorCota([limite, usuario].joined(separator: "\n")))
        #expect(!transcricaoAindaParadaPorCota([limite, outroErro].joined(separator: "\n")))
        #expect(!transcricaoAindaParadaPorCota(""))
        // Primeira linha cortada pela leitura do fim do arquivo: ignorada.
        #expect(transcricaoAindaParadaPorCota("ror\":\"x\"}\n" + limite))
    }

    @Test func paradaLogoDepoisDeRetomadaNaoUsaALeitura() {
        var r = RetomadaPorCota()
        parar(&r, em: agora)
        _ = r.avaliar(cotaDaContaAtiva: nil, contaTrocouEm: agora.addingTimeInterval(5), agora: agora.addingTimeInterval(10))
        let enviadas = r.concluir(agora: agora.addingTimeInterval(40))
        #expect(enviadas?.count == 1)
        #expect(r.retomadas["app1"] == agora.addingTimeInterval(40))

        // Parou de novo 5 min depois: a leitura boa não basta.
        let t = agora.addingTimeInterval(40 + 300)
        parar(&r, em: t)
        #expect(r.paradas.first?.semGatilhoDeLeitura == true)
        let boa = Cota(cincoHoras: Janela(uso: 10), semana: Janela(uso: 10), lidaEm: t.addingTimeInterval(60))
        let r1 = r.avaliar(cotaDaContaAtiva: boa, contaTrocouEm: agora.addingTimeInterval(5), agora: t.addingTimeInterval(70))
        #expect(!r1)
        #expect(r.contagem == nil)
        // A troca de conta ainda vale.
        _ = r.avaliar(cotaDaContaAtiva: boa, contaTrocouEm: t.addingTimeInterval(80), agora: t.addingTimeInterval(90))
        #expect(r.contagem != nil)

        // 20 min depois da retomada, a parada nova volta ao normal.
        var r2 = RetomadaPorCota(estado: EstadoDaRetomada(paradas: [], retomadas: ["app1": agora]))
        parar(&r2, em: agora.addingTimeInterval(1_200))
        #expect(r2.paradas.first?.semGatilhoDeLeitura == false)
    }

    @Test func naoRepeteAMesmaSessaoDoApp() {
        var r = RetomadaPorCota()
        parar(&r, sessao: "s1", app: "app1", em: agora)
        parar(&r, sessao: "s2", app: "app1", em: agora.addingTimeInterval(1))
        parar(&r, sessao: "s3", app: "app2", em: agora.addingTimeInterval(2))
        _ = r.avaliar(cotaDaContaAtiva: nil, contaTrocouEm: agora.addingTimeInterval(5), agora: agora.addingTimeInterval(10))
        let enviadas = r.concluir(agora: agora.addingTimeInterval(40))
        #expect(enviadas?.map(\.sessaoDoApp) == ["app1", "app2"])
    }

    @Test func estadoAntigoEmListaAindaLe() throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let antigo = #"[{"sessao":"s","sessaoDoApp":"a","pasta":"/p","paradaEm":"2026-12-05T01:57:28Z"}]"#
        let e = try #require(EstadoDaRetomada.decodificar(Data(antigo.utf8)))
        #expect(e.paradas.map(\.sessao) == ["s"] && e.retomadas.isEmpty)
        #expect(e.paradas[0].semGatilhoDeLeitura == false && e.paradas[0].transcricao == nil)
        let novo = try #require(EstadoDaRetomada.decodificar(e.codificar()))
        #expect(novo == e)
    }

    @Test func operadorDigitandoNoClaude() {
        #expect(!podeEscreverAgora(claudeNaFrente: true, segundosDesdeTecla: 2))
        #expect(podeEscreverAgora(claudeNaFrente: true, segundosDesdeTecla: 6))
        #expect(podeEscreverAgora(claudeNaFrente: false, segundosDesdeTecla: 0))
    }
}
