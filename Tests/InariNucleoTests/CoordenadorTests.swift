import Foundation
import Testing
@testable import InariNucleo

private func envelope(
    _ nome: String, sessao: String = "s1", pasta: String = "/tmp/projeto",
    ferramenta: String? = nil, entrada: ValorJSON? = nil, agente: String? = nil,
    tipoDeAviso: String? = nil, motivo: String? = nil
) -> Envelope {
    Envelope(
        id: UUID(),
        evento: EventoDeHook(
            nome: nome, sessao: sessao, pasta: pasta, ferramenta: ferramenta, entrada: entrada,
            tipoDeAviso: tipoDeAviso, motivo: motivo, agente: agente))
}

private func comando(_ texto: String) -> ValorJSON { .objeto(["command": .texto(texto)]) }

/// Espera, pelo `observar()`, a lista satisfazer a condição (sem relógio).
private func aguardar(
    _ coordenador: Coordenador, _ condicao: @Sendable ([Pendencia]) -> Bool
) async -> [Pendencia] {
    for await lista in await coordenador.observar() where condicao(lista) { return lista }
    return []
}

private final class Marca: @unchecked Sendable {
    private let trava = NSLock()
    private var _valor = false
    var valor: Bool { trava.withLock { _valor } }
    func ligar() { trava.withLock { _valor = true } }
}

@Suite(.timeLimit(.minutes(1))) struct CoordenadorTests {
    @Test func permissaoViraPendenciaEAguarda() async {
        let c = Coordenador()
        let env = envelope("PermissionRequest", ferramenta: "Bash")
        let terminou = Marca()
        let tarefa = Task {
            let d = await c.receber(env)
            terminou.ligar()
            return d
        }
        let lista = await aguardar(c) { $0.count == 1 }
        #expect(lista.first?.id == env.id)
        #expect(lista.first?.tipo == .permissao)
        #expect(lista.first?.projeto == "projeto")
        #expect(lista.first?.expiraEm != nil)
        #expect(!terminou.valor)
        await c.decidir(env.id, .permitir)
        #expect(await tarefa.value == .permitir)
        #expect(await c.pendencias.isEmpty)
    }

    @Test func perguntaViraPendencia() async {
        let c = Coordenador()
        let env = envelope("PreToolUse", ferramenta: "AskUserQuestion")
        let tarefa = Task { await c.receber(env) }
        let lista = await aguardar(c) { $0.count == 1 }
        #expect(lista.first?.tipo == .pergunta)
        await c.decidir(env.id, .responder(respostas: ["a": "b"]))
        #expect(await tarefa.value == .responder(respostas: ["a": "b"]))
    }

    @Test func doisPedidosNaoSeCruzam() async {
        let c = Coordenador()
        let a = envelope("PermissionRequest", sessao: "A", ferramenta: "Bash")
        let b = envelope("PermissionRequest", sessao: "B", ferramenta: "Bash")
        let ta = Task { await c.receber(a) }
        _ = await aguardar(c) { $0.count == 1 }
        let tb = Task { await c.receber(b) }
        _ = await aguardar(c) { $0.count == 2 }
        await c.decidir(b.id, .negar(mensagem: "não"))
        #expect(await tb.value == .negar(mensagem: "não"))
        let restantes = await c.pendencias
        #expect(restantes.map(\.id) == [a.id])
        await c.decidir(a.id, .permitir)
        #expect(await ta.value == .permitir)
    }

    /// Reproduz o sumiço do INA-F15 (o pedido ficou 3 min sem resposta; aqui o prazo é encurtado).
    @Test func pedidoVencidoFicaSoltoNoApp() async {
        let c = Coordenador(esperaMaxima: .milliseconds(50))
        let d = await c.receber(envelope("PermissionRequest", ferramenta: "Bash"))
        #expect(d == .semDecisao)
        let lista = await c.pendencias
        #expect(lista.count == 1)
        #expect(lista.first?.soltoNoApp == true)
        #expect(lista.first?.expiraEm == nil)
    }

    /// Cria um pedido vivo e o solta, sem relógio.
    private func soltoNoApp(_ c: Coordenador, sessao: String = "s1", agente: String? = nil) async -> UUID {
        let env = envelope("PermissionRequest", sessao: sessao, ferramenta: "Bash", agente: agente)
        let tarefa = Task { await c.receber(env) }
        _ = await aguardar(c) { $0.contains { $0.id == env.id } }
        await c.soltar(env.id)
        _ = await tarefa.value
        return env.id
    }

    @Test func soltoSaiPeloPostToolBatchEStop() async {
        let c = Coordenador()
        let id1 = await soltoNoApp(c, sessao: "s1")
        let id2 = await soltoNoApp(c, sessao: "s2")
        _ = await c.receber(envelope("PostToolBatch", sessao: "s1"))
        #expect(await c.pendencias.map(\.id) == [id2])
        _ = await c.receber(envelope("Stop", sessao: "s2"))
        #expect(await c.pendencias.isEmpty)
        _ = id1
    }

    @Test func soltoSaiPorNovoPromptOuFimDaSessao() async {
        let c = Coordenador()
        _ = await soltoNoApp(c, sessao: "s1")
        let deOutraSessao = await soltoNoApp(c, sessao: "s2")
        _ = await c.receber(envelope("UserPromptSubmit", sessao: "s1"))
        #expect(await c.pendencias.map(\.id) == [deOutraSessao])
        _ = await c.receber(envelope("SessionEnd", sessao: "s1", motivo: "other"))
        #expect(await c.pendencias.map(\.id) == [deOutraSessao])
        let outro = await soltoNoApp(c, sessao: "s1")
        _ = await c.receber(envelope("SessionEnd", sessao: "s1", motivo: "other"))
        #expect(await c.pendencias.map(\.id) == [deOutraSessao])
        _ = outro
    }

    @Test func soltarLiberaOHookEMantemOCartao() async {
        let c = Coordenador()
        let env = envelope("PermissionRequest", ferramenta: "Bash")
        let tarefa = Task { await c.receber(env) }
        _ = await aguardar(c) { $0.count == 1 }
        await c.soltar(env.id)
        #expect(await tarefa.value == .semDecisao)
        let depois = await c.pendencias
        #expect(depois.count == 1)
        #expect(depois.first?.soltoNoApp == true)
        await c.soltar(env.id)
        #expect(await c.pendencias == depois)
    }

    @Test func decidirSoltoRemove() async {
        let c = Coordenador()
        let id = await soltoNoApp(c)
        await c.decidir(id, .permitir)
        #expect(await c.pendencias.isEmpty)
    }

    @Test func abandonarSoltoNaoRemove() async {
        let c = Coordenador()
        let id = await soltoNoApp(c)
        await c.abandonar(id)
        #expect(await c.pendencias.map(\.id) == [id])
    }

    /// O pedido vencido fica, solto; o clique tardio nele é só Dispensar (não trava, não decide nada).
    @Test func cliqueTardioNaoFazNada() async {
        let c = Coordenador(esperaMaxima: .milliseconds(50))
        let env = envelope("PermissionRequest", ferramenta: "Bash")
        _ = await c.receber(env)
        let outra = envelope("Notification", sessao: "outra", tipoDeAviso: "idle_prompt")
        _ = await c.receber(outra)
        await c.decidir(env.id, .permitir)
        #expect(await c.pendencias.map(\.id) == [outra.id])
    }

    @Test func abandonarLibera() async {
        let c = Coordenador()
        let env = envelope("PermissionRequest", ferramenta: "Bash")
        let tarefa = Task { await c.receber(env) }
        _ = await aguardar(c) { $0.count == 1 }
        await c.abandonar(env.id)
        #expect(await tarefa.value == .semDecisao)
        #expect(await c.pendencias.isEmpty)
    }

    @Test func sessaoParadaUmaPorSessao() async {
        let c = Coordenador()
        _ = await c.receber(envelope("Notification", tipoDeAviso: "idle_prompt"))
        _ = await c.receber(envelope("Notification", tipoDeAviso: "idle_prompt"))
        #expect(await c.pendencias.count == 1)
        #expect(await c.pendencias.first?.tipo == .sessaoParada)
        _ = await c.receber(envelope("UserPromptSubmit"))
        #expect(await c.pendencias.isEmpty)
    }

    @Test func notificationDeOutroTipoNaoGeraPendencia() async {
        let c = Coordenador()
        let d = await c.receber(envelope("Notification", tipoDeAviso: "permission_prompt"))
        #expect(d == .semDecisao)
        #expect(await c.pendencias.isEmpty)
    }

    @Test func eventoComumNaoGeraPendencia() async {
        let c = Coordenador()
        let d = await c.receber(envelope("SessionStart"))
        #expect(d == .semDecisao)
        #expect(await c.pendencias.isEmpty)
    }

    /// Pedido do operador: o cartão "Esperando você" a cada fim de turno incomodava.
    @Test func fimDeTurnoNaoGeraPendencia() async {
        let c = Coordenador()
        let d = await c.receber(envelope("Stop"))
        #expect(d == .semDecisao)
        #expect(await c.pendencias.isEmpty)
    }

    @Test func sessaoParadaSaiSoComSessionEndQueNaoSejaOther() async {
        let c = Coordenador()
        _ = await c.receber(envelope("Notification", tipoDeAviso: "idle_prompt"))
        _ = await c.receber(envelope("SessionEnd", motivo: "other"))
        #expect(await c.pendencias.count == 1)
        _ = await c.receber(envelope("SessionEnd", motivo: "clear"))
        #expect(await c.pendencias.isEmpty)
    }

    @Test func turnoFalhouSaiNoNovoPrompt() async {
        let c = Coordenador()
        _ = await c.receber(envelope("StopFailure"))
        #expect(await c.pendencias.first?.tipo == .turnoFalhou)
        #expect(await c.pendencias.first?.expiraEm == nil)
        _ = await c.receber(envelope("UserPromptSubmit", sessao: "outra"))
        #expect(await c.pendencias.count == 1)
        _ = await c.receber(envelope("UserPromptSubmit"))
        #expect(await c.pendencias.isEmpty)
    }

    @Test func permissaoRemoveSessaoParadaDaMesmaSessao() async {
        let c = Coordenador()
        _ = await c.receber(envelope("Notification", tipoDeAviso: "idle_prompt"))
        _ = await c.receber(envelope("Notification", sessao: "s2", tipoDeAviso: "idle_prompt"))
        let env = envelope("PermissionRequest", ferramenta: "Bash")
        let tarefa = Task { await c.receber(env) }
        let lista = await aguardar(c) { $0.contains { $0.id == env.id } }
        #expect(lista.map(\.sessao).sorted() == ["s1", "s2"])
        #expect(lista.filter { $0.tipo == .sessaoParada }.map(\.sessao) == ["s2"])
        await c.decidir(env.id, .permitir)
        _ = await tarefa.value
    }

    @Test func permissaoNaoSaiPorUserPromptNemSessionEnd() async {
        let c = Coordenador()
        let env = envelope("PermissionRequest", ferramenta: "Bash")
        let tarefa = Task { await c.receber(env) }
        _ = await aguardar(c) { $0.count == 1 }
        _ = await c.receber(envelope("UserPromptSubmit"))
        _ = await c.receber(envelope("SessionEnd", motivo: "clear"))
        #expect(await c.pendencias.count == 1)
        await c.abandonar(env.id)
        _ = await tarefa.value
    }

    @Test func decidirSessaoParadaDispensa() async {
        let c = Coordenador()
        _ = await c.receber(envelope("Notification", tipoDeAviso: "idle_prompt"))
        let id = await c.pendencias[0].id
        await c.decidir(id, .semDecisao)
        #expect(await c.pendencias.isEmpty)
        _ = await c.receber(envelope("Notification", tipoDeAviso: "idle_prompt"))
        await c.abandonar(await c.pendencias[0].id)
        #expect(await c.pendencias.isEmpty)
    }

    @Test func observarEmiteAtualEMudancasParaVariosObservadores() async {
        let c = Coordenador()
        var a = await c.observar().makeAsyncIterator()
        var b = await c.observar().makeAsyncIterator()
        #expect(await a.next()?.isEmpty == true)
        #expect(await b.next()?.isEmpty == true)
        _ = await c.receber(envelope("Notification", tipoDeAviso: "idle_prompt"))
        #expect(await a.next()?.count == 1)
        #expect(await b.next()?.count == 1)
    }

    @Test func idRepetidoRecusado() async {
        let c = Coordenador()
        let env = envelope("PermissionRequest", ferramenta: "Bash")
        let primeiro = Task { await c.receber(env) }
        _ = await aguardar(c) { $0.count == 1 }
        #expect(await c.receber(env) == .semDecisao)
        #expect(await c.pendencias.count == 1)
        await c.decidir(env.id, .permitir)
        #expect(await primeiro.value == .permitir)
        // id de aviso já na lista também é recusado
        let parada = envelope("Notification", tipoDeAviso: "idle_prompt")
        _ = await c.receber(parada)
        _ = await c.receber(Envelope(id: parada.id, evento: envelope("Notification", sessao: "s9", tipoDeAviso: "idle_prompt").evento))
        #expect(await c.pendencias.map(\.sessao) == ["s1"])
    }

    @Test func abandonarAntesDoReceber() async {
        let c = Coordenador()
        let env = envelope("PermissionRequest", ferramenta: "Bash")
        await c.abandonar(env.id)
        #expect(await c.receber(env) == .semDecisao)
        #expect(await c.pendencias.isEmpty)
    }

    // MARK: Pedido decidido no app do Claude (INA-F11)
    // Medido no Claude Code 2.1.335: Permitir ou Negar no app não derrubam o hook. O que chega logo
    // depois é o `PostToolBatch` do agente (lote de ferramentas terminado) e, no fim, o `Stop`.

    @Test func decididoNoAppFechaPeloPostToolBatch() async {
        let c = Coordenador()
        let env = envelope("PermissionRequest", ferramenta: "Bash", entrada: comando("touch a"))
        let tarefa = Task { await c.receber(env) }
        _ = await aguardar(c) { $0.count == 1 }
        _ = await c.receber(envelope("PostToolBatch"))
        #expect(await tarefa.value == .semDecisao)
        #expect(await c.pendencias.isEmpty)
    }

    /// Lote de outra sessão ou de outro agente (subagente em paralelo) não fecha o pedido.
    @Test func postToolBatchDeOutraSessaoOuAgenteNaoFecha() async {
        let c = Coordenador()
        let env = envelope("PermissionRequest", ferramenta: "Bash", entrada: comando("touch a"))
        let sub = envelope("PermissionRequest", ferramenta: "Bash", entrada: comando("touch a"), agente: "sub1")
        let tarefa = Task { await c.receber(env) }
        _ = await aguardar(c) { $0.count == 1 }
        let tsub = Task { await c.receber(sub) }
        _ = await aguardar(c) { $0.count == 2 }
        _ = await c.receber(envelope("PostToolBatch", sessao: "s2"))
        _ = await c.receber(envelope("PostToolBatch", agente: "sub2"))
        #expect(await c.pendencias.count == 2)
        _ = await c.receber(envelope("PostToolBatch", agente: "sub1"))
        #expect(await tsub.value == .semDecisao)
        #expect(await c.pendencias.map(\.id) == [env.id])
        await c.decidir(env.id, .permitir)
        #expect(await tarefa.value == .permitir)
    }

    @Test func stopFechaPedidosDaSessao() async {
        let c = Coordenador()
        let a = envelope("PermissionRequest", ferramenta: "Bash", entrada: comando("a"))
        let p = envelope("PreToolUse", ferramenta: "AskUserQuestion", agente: "sub1")
        let b = envelope("PermissionRequest", sessao: "s2", ferramenta: "Bash", entrada: comando("a"))
        let ta = Task { await c.receber(a) }
        _ = await aguardar(c) { $0.count == 1 }
        let tp = Task { await c.receber(p) }
        _ = await aguardar(c) { $0.count == 2 }
        let tb = Task { await c.receber(b) }
        _ = await aguardar(c) { $0.count == 3 }
        _ = await c.receber(envelope("Stop"))
        #expect(await ta.value == .semDecisao)
        #expect(await tp.value == .semDecisao)
        #expect(await c.pendencias.map(\.id) == [b.id])
        _ = await c.receber(envelope("StopFailure", sessao: "s2"))
        #expect(await tb.value == .semDecisao)
        #expect(await c.pendencias.map(\.tipo) == [.turnoFalhou])
    }

    @Test func stopNaoMexeEmAvisos() async {
        let c = Coordenador()
        _ = await c.receber(envelope("Notification", tipoDeAviso: "idle_prompt"))
        _ = await c.receber(envelope("StopFailure", sessao: "s2"))
        _ = await c.receber(envelope("Stop"))
        _ = await c.receber(envelope("Stop", sessao: "s2"))
        #expect(await c.pendencias.map(\.tipo) == [.sessaoParada, .turnoFalhou])
    }

    @Test func esperaMaximaPadraoMenorQueADoHook() {
        #expect(Coordenador.esperaMaximaPadrao == .seconds(115))
    }
}
