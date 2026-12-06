import Foundation
import Testing
@testable import InariNucleo

@Suite struct VigiaDeTravamentoTests {
    private func ev(
        _ nome: String, _ ferramenta: String? = nil, _ entrada: [String: ValorJSON]? = nil,
        sessao: String = "s1", agente: String? = nil, id: String? = nil, erro: String? = nil,
        interrompido: Bool? = nil, aviso: String? = nil
    ) -> EventoDeHook {
        EventoDeHook(
            nome: nome, sessao: sessao, pasta: "/x", ferramenta: ferramenta, entrada: entrada.map { .objeto($0) },
            tipoDeAviso: aviso, agente: agente, erro: erro, idDaFerramenta: id, interrompido: interrompido)
    }

    private func bash(_ comando: String, _ extra: [String: ValorJSON] = [:]) -> [String: ValorJSON] {
        ["command": .texto(comando)].merging(extra) { a, _ in a }
    }

    /// Prompt em 0 e uma rodada de `Read` no mesmo instante (prova que os hooks de toda ferramenta estão instalados).
    private func vigiaComPrompt() -> VigiaDeTravamento {
        var v = VigiaDeTravamento()
        v.registrar(ev("UserPromptSubmit"), produto: .claude, em: 0)
        v.registrar(ev("PreToolUse", "Read"), produto: .claude, em: 0)
        v.registrar(ev("PostToolUse", "Read"), produto: .claude, em: 0)
        v.registrar(ev("PostToolBatch"), produto: .claude, em: 0)
        return v
    }

    /// Uma rodada do Claude: Pre + Post + PostToolBatch.
    private func rodada(_ v: inout VigiaDeTravamento, _ comando: String, em t: TimeInterval) {
        v.registrar(ev("PreToolUse", "Bash", bash(comando)), produto: .claude, em: t)
        v.registrar(ev("PostToolUse", "Bash", bash(comando)), produto: .claude, em: t + 1)
        v.registrar(ev("PostToolBatch"), produto: .claude, em: t + 2)
    }

    /// Hooks antigos (sem `PreToolUse` de toda ferramenta): não dá para saber se um comando roda, então o silêncio não alarma.
    @Test func semPreToolUseOSilencioNaoAlarma() {
        var v = VigiaDeTravamento()
        v.registrar(ev("UserPromptSubmit"), produto: .claude, em: 0)
        v.registrar(ev("PostToolUse", "Read"), produto: .claude, em: 10)
        #expect(v.alarme(de: "s1", em: 5000) == nil)
    }

    @Test func turnoSemEventoPorUmaHoraExpira() {
        var v = VigiaDeTravamento(limites: LimitesDeTravamento(abandono: 100))
        v.registrar(ev("UserPromptSubmit"), produto: .claude, em: 0)
        v.registrar(ev("PreToolUse", "Bash", bash("sleep 1")), produto: .claude, em: 0)
        #expect(v.expirarAbandonadas(em: 150) == [])
        #expect(v.expirarAbandonadas(em: 181) == ["s1"])
        #expect(v.sessoesEmTurno == [])
        #expect(v.alarme(de: "s1", em: 200) == nil)
    }

    @Test func esperaSemPrazoNuncaExpira() {
        var v = VigiaDeTravamento(limites: LimitesDeTravamento(abandono: 100))
        v.registrar(ev("UserPromptSubmit"), produto: .claude, em: 0)
        v.registrar(ev("PreToolUse", "AskUserQuestion"), produto: .claude, em: 0)
        #expect(v.expirarAbandonadas(em: 10_000) == [])
        #expect(v.sessoesEmTurno == ["s1"])
    }

    @Test func silencioDeDezMinutosAlarma() {
        var v = vigiaComPrompt()
        v.registrar(ev("PostToolUse", "Read"), produto: .claude, em: 10)
        #expect(v.alarme(de: "s1", em: 609) == nil)
        #expect(v.alarme(de: "s1", em: 611) == .semProgresso(minutos: 10))
    }

    @Test func bashComTimeoutLongoNaoAlarmaAntesDoPrazo() {
        var v = vigiaComPrompt()
        v.registrar(ev("PreToolUse", "Bash", bash("x", ["timeout": .numero(600000)])), produto: .claude, em: 10)
        #expect(v.alarme(de: "s1", em: 669) == nil)
        #expect(v.alarme(de: "s1", em: 671) != nil)
    }

    @Test func bashSemTimeoutUsaDezMinutos() {
        var v = vigiaComPrompt()
        v.registrar(ev("PreToolUse", "Bash", bash("x")), produto: .claude, em: 10)
        #expect(v.alarme(de: "s1", em: 609) == nil)
        #expect(v.alarme(de: "s1", em: 611) != nil)
    }

    @Test func esperaHumanaNaoAlarma() {
        var v = vigiaComPrompt()
        v.registrar(ev("PreToolUse", "AskUserQuestion"), produto: .claude, em: 10)
        #expect(v.alarme(de: "s1", em: 5000) == nil)
        var c = VigiaDeTravamento()
        c.registrar(ev("UserPromptSubmit"), produto: .codex, em: 0)
        c.registrar(ev("PreToolUse", "wait"), produto: .codex, em: 10)
        #expect(c.alarme(de: "s1", em: 5000) == nil)
    }

    @Test func subagenteContaComoProgresso() {
        var v = vigiaComPrompt()
        v.registrar(ev("PreToolUse", "Agent"), produto: .claude, em: 10)
        for t in stride(from: 300.0, through: 1500, by: 300) {
            v.registrar(ev("PostToolUse", "Read", agente: "a1"), produto: .claude, em: t)
        }
        #expect(v.alarme(de: "s1", em: 1500) == nil)
        #expect(v.alarme(de: "s1", em: 2101) == .semProgresso(minutos: 10))
    }

    @Test func fimDeTurnoApagaAlarme() {
        let fins: [EventoDeHook] = [
            ev("Stop"), ev("Notification", aviso: "idle_prompt"), ev("StopFailure"),
            ev("PostToolUseFailure", "Bash", interrompido: true), ev("SessionEnd"), ev("Interrupt"),
        ]
        for fim in fins {
            var v = vigiaComPrompt()
            #expect(v.alarme(de: "s1", em: 700) != nil)
            v.registrar(fim, produto: .claude, em: 701)
            #expect(v.alarme(de: "s1", em: 5000) == nil, "\(fim.nome)")
            #expect(v.sessoesEmTurno.isEmpty)
        }
    }

    @Test func cincoRodadasIguaisAlarmam() {
        var v = vigiaComPrompt()
        for i in 0..<4 { rodada(&v, "ls", em: Double(i) * 10) }
        #expect(v.alarme(de: "s1", em: 40) == nil)
        rodada(&v, "ls", em: 40)
        #expect(v.alarme(de: "s1", em: 43) == .mesmaAcao(ferramenta: "Bash", vezes: 5))
        rodada(&v, "pwd", em: 50)
        #expect(v.alarme(de: "s1", em: 53) == nil)
    }

    @Test func rodadasIguaisLentasNaoAlarmam() {
        var v = vigiaComPrompt()
        for i in 0..<5 { rodada(&v, "ls", em: Double(i) * 100) }
        #expect(v.alarme(de: "s1", em: 403) == nil)
    }

    /// A janela olha as últimas cinco rodadas: um laço que acelera depois de começar devagar alarma.
    @Test func lacoQueAceleraAlarma() {
        var v = vigiaComPrompt()
        for i in 0..<5 { rodada(&v, "ls", em: Double(i) * 400) }
        for i in 1...3 { rodada(&v, "ls", em: 1600 + Double(i) * 10) }
        #expect(v.alarme(de: "s1", em: 1633) == nil)
        rodada(&v, "ls", em: 1640)
        #expect(v.alarme(de: "s1", em: 1643) == .mesmaAcao(ferramenta: "Bash", vezes: 9))
    }

    @Test func chamadasIguaisNoMesmoLoteNaoSaoLaco() {
        var v = vigiaComPrompt()
        for i in 0..<5 { v.registrar(ev("PreToolUse", "Bash", bash("ls")), produto: .claude, em: Double(i)) }
        v.registrar(ev("PostToolBatch"), produto: .claude, em: 6)
        #expect(v.alarme(de: "s1", em: 7) == nil)
    }

    private func rodadaComErro(_ v: inout VigiaDeTravamento, em t: TimeInterval) {
        v.registrar(ev("PreToolUse", "mcp__x__y", ["a": .numero(1)]), produto: .claude, em: t)
        v.registrar(ev("PostToolUseFailure", "mcp__x__y", erro: "Error POSTing to endpoint:"), produto: .claude, em: t + 1)
        v.registrar(ev("PostToolBatch"), produto: .claude, em: t + 2)
    }

    @Test func mesmoErroCincoVezesAlarma() {
        var v = vigiaComPrompt()
        for i in 0..<4 { rodadaComErro(&v, em: Double(i) * 10) }
        #expect(v.alarme(de: "s1", em: 40) == nil)
        rodadaComErro(&v, em: 40)
        #expect(v.alarme(de: "s1", em: 43) == .mesmoErro(erro: "Error POSTing to endpoint:", vezes: 5))
        rodada(&v, "ls", em: 50)
        #expect(v.alarme(de: "s1", em: 53) == nil)
    }

    @Test func rodadaComSucessoZeraOErro() {
        var v = vigiaComPrompt()
        for i in 0..<3 { rodadaComErro(&v, em: Double(i) * 10) }
        rodada(&v, "ls", em: 30)
        for i in 4..<6 { rodadaComErro(&v, em: Double(i) * 10) }
        #expect(v.alarme(de: "s1", em: 63) == nil)
    }

    @Test func codexFechaRodadaNoPostToolUse() {
        var v = VigiaDeTravamento()
        v.registrar(ev("UserPromptSubmit"), produto: .codex, em: 0)
        for i in 0..<5 {
            let t = Double(i) * 10
            v.registrar(ev("PreToolUse", "Bash", bash("ls")), produto: .codex, em: t)
            v.registrar(ev("PostToolUse", "Bash", bash("ls")), produto: .codex, em: t + 1)
        }
        #expect(v.alarme(de: "s1", em: 42) == .mesmaAcao(ferramenta: "Bash", vezes: 5))
    }

    @Test func ignorarValeAteOProximoPrompt() {
        var v = vigiaComPrompt()
        #expect(v.alarme(de: "s1", em: 700) != nil)
        v.registrar(ev("PostToolUse", "Read"), produto: .claude, em: 701)
        v.ignorar("s1")
        #expect(v.alarme(de: "s1", em: 100_000) == nil)
        v.registrar(ev("UserPromptSubmit"), produto: .claude, em: 200_000)
        #expect(v.alarme(de: "s1", em: 200_700) == .semProgresso(minutos: 11))
    }

    @Test func sessaoDesconhecidaForaDeTurnoNaoAlarma() {
        var v = VigiaDeTravamento()
        v.registrar(ev("Stop"), produto: .claude, em: 0)
        #expect(v.alarme(de: "s1", em: 5000) == nil)
        #expect(v.sessoesEmTurno.isEmpty)
    }

    @Test func frases() {
        #expect(MotivoDeTravamento.semProgresso(minutos: 12).frase == "Nenhum passo novo há 12 min.")
        #expect(MotivoDeTravamento.mesmaAcao(ferramenta: "Bash", vezes: 5).frase
            == "Repetiu Bash com a mesma entrada 5 vezes seguidas.")
        #expect(MotivoDeTravamento.mesmoErro(erro: "falhou", vezes: 5).frase == "O mesmo erro 5 vezes seguidas: falhou")
        let longo = String(repeating: "a", count: 120) + "\nsegunda linha"
        #expect(MotivoDeTravamento.mesmoErro(erro: longo, vezes: 5).frase
            == "O mesmo erro 5 vezes seguidas: " + String(repeating: "a", count: 80) + "…")
    }
}
