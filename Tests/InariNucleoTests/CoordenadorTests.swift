import Foundation
import Testing
@testable import InariNucleo

private func envelope(
    _ nome: String, sessao: String = "s1", pasta: String = "/tmp/projeto",
    ferramenta: String? = nil, entrada: ValorJSON? = nil, agente: String? = nil,
    tipoDeAviso: String? = nil, motivo: String? = nil, origem: String? = nil, resposta: ValorJSON? = nil,
    ultimaMensagem: String? = nil, produto: Produto? = nil, idDaFerramenta: String? = nil
) -> Envelope {
    Envelope(
        id: UUID(),
        evento: EventoDeHook(
            nome: nome, sessao: sessao, pasta: pasta, ferramenta: ferramenta, entrada: entrada,
            tipoDeAviso: tipoDeAviso, motivo: motivo, origem: origem, ultimaMensagem: ultimaMensagem,
            agente: agente, resposta: resposta, idDaFerramenta: idDaFerramenta),
        produto: produto)
}

private func comando(_ texto: String) -> ValorJSON { .objeto(["command": .texto(texto)]) }

private let iniciarSessao = "mcp__ccd_session__start_session"
private let dispensarTarefa = "mcp__ccd_session__dismiss_task"

private func proposta(
    _ nome: String, sessao: String = "s1", agente: String? = nil, initiation: String? = nil,
    titulo: String = "Migrar o cofre", proposalId: String? = nil, resposta: ValorJSON? = nil
) -> Envelope {
    var campos: [String: ValorJSON] = ["title": .texto(titulo)]
    if let initiation { campos["initiation"] = .texto(initiation) }
    if let proposalId { campos["proposal_id"] = .texto(proposalId) }
    return envelope(
        nome, sessao: sessao, ferramenta: iniciarSessao, entrada: .objeto(campos), agente: agente, resposta: resposta)
}

private func respostaDaProposta(_ tarefa: String) -> ValorJSON {
    .lista([.objeto(["type": .texto("text"), "text": .texto("Proposed \"x\" (task_id: \(tarefa)). Waits 7 days.")])])
}

/// Entrega os envelopes em ordem e devolve as pendências no fim.
private func entregar(_ c: Coordenador, _ envelopes: Envelope...) async -> [Pendencia] {
    for e in envelopes { _ = await c.receber(e) }
    return await c.pendencias
}

/// Espera, pelo `observar()`, a lista satisfazer a condição (sem relógio).
private func aguardar(
    _ coordenador: Coordenador, _ condicao: @Sendable ([Pendencia]) -> Bool
) async -> [Pendencia] {
    for await lista in await coordenador.observar() where condicao(lista) { return lista }
    return []
}

/// Relógio injetado que só anda quando o teste manda.
private final class Relogio: @unchecked Sendable {
    private let trava = NSLock()
    private var _agora: TimeInterval = 0
    var agora: TimeInterval { trava.withLock { _agora } }
    func ir(para t: TimeInterval) { trava.withLock { _agora = t } }
}

private final class Marca: @unchecked Sendable {
    private let trava = NSLock()
    private var _valor = false
    var valor: Bool { trava.withLock { _valor } }
    func ligar() { trava.withLock { _valor = true } }
}

/// Lê os próximos `n` sinais do coordenador (o stream espera, sem relógio; o limite da suíte corta se faltar).
private func proximosSinais(_ c: Coordenador, _ n: Int) async -> [SinalDoClaude] {
    var lidos: [SinalDoClaude] = []
    guard n > 0 else { return lidos }
    for await sinal in c.sinais {
        lidos.append(sinal)
        if lidos.count == n { break }
    }
    return lidos
}

@Suite(.timeLimit(.minutes(1))) struct CoordenadorTests {
    @Test func cadaEventoDaSessaoEmiteSeuSinal() async {
        let c = Coordenador()
        _ = await c.receber(envelope("SessionStart", sessao: "a"))
        _ = await c.receber(envelope("UserPromptSubmit", sessao: "a"))
        _ = await c.receber(envelope("Stop", sessao: "a"))
        _ = await c.receber(envelope("StopFailure", sessao: "b"))
        _ = await c.receber(envelope("SessionEnd", sessao: "a", motivo: "logout"))
        let sinais = await proximosSinais(c, 5)
        #expect(sinais == [
            .sessaoComecou(sessao: "a"), .pedidoEnviado(sessao: "a"), .respondeu(sessao: "a"),
            .falhou(sessao: "b"), .sessaoTerminou(sessao: "a"),
        ])
    }

    /// Esc no meio do turno não manda Stop; a sessão parada esperando (idle_prompt) para de "trabalhar".
    @Test func sessaoParadaEmiteSinal() async {
        let c = Coordenador()
        _ = await c.receber(envelope("Notification", sessao: "a", tipoDeAviso: "idle_prompt"))
        let sinais = await proximosSinais(c, 1)
        #expect(sinais == [.ficouParada(sessao: "a")])
    }

    /// O `idle_prompt` não traz a última fala (INA-F52): ela vem do fim do transcript.
    @Test func sessaoParadaLeAUltimaFalaDoTranscript() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("f52-\(UUID().uuidString).jsonl")
        try #"{"type":"assistant","message":{"content":[{"type":"text","text":"Gate verde. Posso mergear?"}]}}"#
            .write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        var aviso = envelope("Notification", tipoDeAviso: "idle_prompt")
        aviso.evento.transcricao = url.path
        let lista = await entregar(Coordenador(), aviso)
        #expect(lista.first?.evento.ultimaMensagem == "Gate verde. Posso mergear?")
    }

    /// /clear e a compactação trocam de sessão na mesma janela: a raposinha não acena tchau nem oi.
    @Test func clearECompactNaoAcenam() async {
        let c = Coordenador()
        _ = await c.receber(envelope("SessionEnd", sessao: "a", motivo: "clear"))
        _ = await c.receber(envelope("SessionStart", sessao: "b", origem: "clear"))
        _ = await c.receber(envelope("SessionStart", sessao: "b", origem: "compact"))
        _ = await c.receber(envelope("SessionStart", sessao: "c", origem: "startup"))
        let sinais = await proximosSinais(c, 1)
        #expect(sinais == [.sessaoComecou(sessao: "c")])
    }

    @Test func sessionEndPorOciosidadeNaoEmiteSinal() async {
        let c = Coordenador()
        _ = await c.receber(envelope("SessionEnd", sessao: "a", motivo: "other"))
        _ = await c.receber(envelope("SessionEnd", sessao: "b", motivo: "logout"))
        let sinais = await proximosSinais(c, 1)
        #expect(sinais == [.sessaoTerminou(sessao: "b")])
    }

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

    // MARK: - Sessão sugerida

    @Test func offerNoPreToolUseViraSessaoSugerida() async {
        let c = Coordenador()
        let lista = await entregar(c, proposta("PreToolUse", initiation: "offer"))
        #expect(lista.count == 1)
        #expect(lista.first?.tipo == .sessaoSugerida)
        #expect(lista.first?.sessao == "s1")
    }

    @Test func ownInitiativeNoPostToolUseViraSessaoSugerida() async {
        let c = Coordenador()
        let lista = await entregar(
            c, proposta("PostToolUse", initiation: "own_initiative", resposta: respostaDaProposta("task_3452b36a")))
        #expect(lista.count == 1)
        #expect(lista.first?.tipo == .sessaoSugerida)
        #expect(propostaDeSessao(lista[0].evento)?.tarefa == "task_3452b36a")
    }

    @Test func userAskedNaoViraCartao() async {
        let c = Coordenador()
        let lista = await entregar(
            c, proposta("PreToolUse", initiation: "user_asked"), proposta("PostToolUse", initiation: "user_asked"),
            proposta("PreToolUse"), proposta("PostToolUse", proposalId: "task_aa"))
        #expect(lista.isEmpty)
    }

    @Test func ownInitiativeRecusadaNaoViraCartao() async {
        let c = Coordenador()
        let lista = await entregar(
            c, proposta("PostToolUse", initiation: "own_initiative", resposta: .texto("Blocked by hook")),
            proposta("PostToolUse", initiation: "own_initiative"))
        #expect(lista.isEmpty)
    }

    @Test func offerSaiNoPostToolBatch() async {
        let c = Coordenador()
        _ = await entregar(c, proposta("PreToolUse", initiation: "offer"))
        let outro = await entregar(c, envelope("PostToolBatch", sessao: "s1", agente: "sub"))
        #expect(outro.count == 1)
        let lista = await entregar(c, envelope("PostToolBatch", sessao: "s1"))
        #expect(lista.isEmpty)
    }

    @Test func offerSaiNoStop() async {
        let c = Coordenador()
        let lista = await entregar(c, proposta("PreToolUse", initiation: "offer"), envelope("Stop"))
        #expect(lista.isEmpty)
    }

    @Test func ownInitiativeNaoSaiNoPostToolBatchNemNoStop() async {
        let c = Coordenador()
        let lista = await entregar(
            c, proposta("PostToolUse", initiation: "own_initiative", resposta: respostaDaProposta("task_aa1")),
            envelope("PostToolBatch"), envelope("Stop"), envelope("StopFailure"))
        #expect(lista.filter { $0.tipo == .sessaoSugerida }.count == 1)
    }

    @Test func ownInitiativeSaiNoDismissTask() async {
        let c = Coordenador()
        let resposta = respostaDaProposta("task_aa1")
        let aberta = await entregar(c, proposta("PostToolUse", initiation: "own_initiative", resposta: resposta))
        #expect(aberta.count == 1)
        let outra = envelope(
            "PostToolUse", ferramenta: dispensarTarefa, entrada: .objeto(["task_id": .texto("task_bb2")]))
        #expect(await entregar(c, outra).count == 1)
        let certa = envelope(
            "PostToolUse", ferramenta: dispensarTarefa, entrada: .objeto(["task_id": .texto("task_aa1")]))
        #expect(await entregar(c, certa).isEmpty)
    }

    @Test func ownInitiativeSaiQuandoAPropostaComeca() async {
        let c = Coordenador()
        _ = await entregar(
            c, proposta("PostToolUse", initiation: "own_initiative", resposta: respostaDaProposta("task_aa1")))
        #expect(await entregar(c, proposta("PostToolUse", sessao: "s2", proposalId: "task_aa1")).count == 1)
        #expect(await entregar(c, proposta("PostToolUse", proposalId: "task_aa1")).isEmpty)
    }

    @Test func sessaoSugeridaSaiNoUserPromptSubmit() async {
        let c = Coordenador()
        _ = await entregar(
            c, proposta("PreToolUse", initiation: "offer"),
            proposta("PostToolUse", initiation: "own_initiative", resposta: respostaDaProposta("task_aa1")),
            proposta("PostToolUse", sessao: "s2", initiation: "own_initiative", resposta: respostaDaProposta("task_cc3")))
        let lista = await entregar(c, envelope("UserPromptSubmit"))
        #expect(lista.map(\.sessao) == ["s2"])
    }

    @Test func sessaoSugeridaSaiNoSessionEndExcetoOther() async {
        let c = Coordenador()
        _ = await entregar(
            c, proposta("PostToolUse", initiation: "own_initiative", resposta: respostaDaProposta("task_aa1")))
        #expect(await entregar(c, envelope("SessionEnd", motivo: "other")).count == 1)
        #expect(await entregar(c, envelope("SessionEnd", motivo: "logout")).isEmpty)
    }

    @Test func mesmaPropostaNaoDuplica() async {
        let c = Coordenador()
        let resposta = respostaDaProposta("task_aa1")
        let own = await entregar(
            c, proposta("PostToolUse", initiation: "own_initiative", resposta: resposta),
            proposta("PostToolUse", initiation: "own_initiative", resposta: resposta))
        #expect(own.count == 1)
        let offer = await entregar(
            c, proposta("PreToolUse", initiation: "offer", titulo: "Outra"),
            proposta("PreToolUse", initiation: "offer", titulo: "Outra"))
        #expect(offer.count == 2)
    }

    // MARK: - INA-F20: sessão sugerida num clique só

    /// Abre o pedido de permissão `own_initiative` e espera o cartão aparecer.
    private func pedirPropria(_ c: Coordenador, titulo: String = "Migrar o cofre") async -> (Envelope, Task<Decisao, Never>) {
        let env = proposta("PermissionRequest", initiation: "own_initiative", titulo: titulo)
        let tarefa = Task { await c.receber(env) }
        _ = await aguardar(c) { $0.contains { $0.id == env.id } }
        return (env, tarefa)
    }

    @Test func encomendaAprovaETrocaNoLugar() async {
        let c = Coordenador()
        let (env, tarefa) = await pedirPropria(c)
        #expect(await c.encomendar(env.id, .criarSessao))
        #expect(await tarefa.value == .permitir)
        let lista = await c.pendencias
        #expect(lista.map(\.id) == [env.id])
        #expect(lista.first?.tipo == .sessaoSugerida)
        #expect(lista.first?.encomenda == .criarSessao)
        #expect(lista.first?.expiraEm == nil)
    }

    @Test func encomendaDepoisDeSoltoNaoAprova() async {
        let c = Coordenador()
        let (env, tarefa) = await pedirPropria(c)
        await c.soltar(env.id)
        #expect(await tarefa.value == .semDecisao)
        #expect(await !c.encomendar(env.id, .fazerAqui))
        let lista = await c.pendencias
        #expect(lista.first?.tipo == .permissao)
        #expect(lista.first?.encomenda == nil)
        #expect(await !c.encomendar(UUID(), .fazerAqui))
    }

    @Test func postToolUseDaEncomendaTrazATarefaENaoDuplica() async {
        let c = Coordenador()
        let (env, tarefa) = await pedirPropria(c)
        _ = await c.encomendar(env.id, .fazerAqui)
        _ = await tarefa.value
        let lista = await entregar(
            c, proposta("PostToolUse", initiation: "own_initiative", resposta: respostaDaProposta("task_ab12")))
        #expect(lista.map(\.id) == [env.id])
        #expect(lista.first?.encomenda == .fazerAqui)
        #expect(propostaDeSessao(lista[0].evento)?.tarefa == "task_ab12")
    }

    @Test func postToolUseDeOutroTituloNaoCasaComAEncomenda() async {
        let c = Coordenador()
        let (env, tarefa) = await pedirPropria(c)
        _ = await c.encomendar(env.id, .criarSessao)
        _ = await tarefa.value
        let lista = await entregar(
            c, proposta("PostToolUse", initiation: "own_initiative", titulo: "Outra", resposta: respostaDaProposta("task_cd34")))
        #expect(lista.count == 2)
        #expect(lista.first { $0.id == env.id }?.evento.nome == "PermissionRequest")
        #expect(lista.last?.encomenda == nil)
    }

    @Test func encomendaRecusadaSai() async {
        let c = Coordenador()
        let (env, tarefa) = await pedirPropria(c)
        _ = await c.encomendar(env.id, .criarSessao)
        _ = await tarefa.value
        let lista = await entregar(c, proposta("PostToolUse", initiation: "own_initiative", resposta: .texto("Blocked")))
        #expect(lista.isEmpty)
    }

    @Test func encomendaSemPostToolUseSaiNoStop() async {
        let c = Coordenador()
        let (env, tarefa) = await pedirPropria(c)
        _ = await c.encomendar(env.id, .criarSessao)
        _ = await tarefa.value
        #expect(await entregar(c, envelope("Stop")).isEmpty)
    }

    @Test func conexaoQueCaiNaoDerrubaAEncomenda() async {
        let c = Coordenador()
        let (env, tarefa) = await pedirPropria(c)
        _ = await c.encomendar(env.id, .criarSessao)
        _ = await tarefa.value
        await c.abandonar(env.id)
        #expect(await c.pendencias.map(\.id) == [env.id])
    }

    @Test func encomendaSaiNoNovoPrompt() async {
        let c = Coordenador()
        let (env, tarefa) = await pedirPropria(c)
        _ = await c.encomendar(env.id, .criarSessao)
        _ = await tarefa.value
        #expect(await entregar(c, envelope("UserPromptSubmit")).isEmpty)
    }

    @Test func encomendaComTarefaNaoSaiNoStop() async {
        let c = Coordenador()
        let (env, tarefa) = await pedirPropria(c)
        _ = await c.encomendar(env.id, .criarSessao)
        _ = await tarefa.value
        let lista = await entregar(
            c, proposta("PostToolUse", initiation: "own_initiative", resposta: respostaDaProposta("task_ab12")),
            envelope("Stop"))
        #expect(lista.map(\.id) == [env.id])
    }

    // MARK: - Codex (INA-F41)

    private func codexParado(sessao: String) -> @Sendable ([Pendencia]) -> Bool {
        { $0.contains { $0.tipo == .sessaoParada && $0.sessao == sessao } }
    }

    @Test func codexStopViraParadaDepoisDaEspera() async {
        let c = Coordenador(esperaAteParada: .milliseconds(20))
        _ = await c.receber(envelope("Stop", ultimaMensagem: "pronto", produto: .codex))
        let lista = await aguardar(c, codexParado(sessao: "s1"))
        #expect(lista.count == 1)
        #expect(lista.first?.produto == .codex)
    }

    @Test func codexStopEmiteFicouParadaAoDisparar() async {
        let c = Coordenador(esperaAteParada: .milliseconds(20))
        _ = await c.receber(envelope("Stop", produto: .codex))
        let sinais = await proximosSinais(c, 2)
        #expect(sinais == [.respondeu(sessao: "s1"), .ficouParada(sessao: "s1")])
    }

    @Test func codexPromptAntesDaEsperaCancelaParada() async {
        let c = Coordenador(esperaAteParada: .milliseconds(20))
        _ = await c.receber(envelope("Stop", sessao: "s1", produto: .codex))
        _ = await c.receber(envelope("UserPromptSubmit", sessao: "s1", produto: .codex))
        _ = await c.receber(envelope("Stop", sessao: "s2", produto: .codex))
        let lista = await aguardar(c, codexParado(sessao: "s2"))
        #expect(!lista.contains { $0.sessao == "s1" })
    }

    @Test func codexInterruptCancelaParadaAgendada() async {
        let c = Coordenador(esperaAteParada: .milliseconds(20))
        _ = await c.receber(envelope("Stop", sessao: "s1", produto: .codex))
        _ = await c.receber(envelope("Interrupt", sessao: "s1", produto: .codex))
        _ = await c.receber(envelope("Stop", sessao: "s2", produto: .codex))
        let lista = await aguardar(c, codexParado(sessao: "s2"))
        #expect(!lista.contains { $0.sessao == "s1" })
    }

    /// Controle: o `Stop` do Codex em `s2`, agendado depois e com a mesma espera, só aparece depois do que `s1`
    /// agendaria. Se o `Stop` do Claude agendasse parada, `s1` estaria na lista quando `s2` aparece.
    @Test func claudeStopSegueSemCartao() async {
        let c = Coordenador(esperaAteParada: .milliseconds(20))
        _ = await c.receber(envelope("Stop", sessao: "s1"))
        _ = await c.receber(envelope("Stop", sessao: "s2", produto: .codex))
        let lista = await aguardar(c, codexParado(sessao: "s2"))
        #expect(lista.map(\.sessao) == ["s2"])
    }

    /// `codex exec`: `Stop` e logo `SessionEnd`. Sem cancelar, um "Esperando você" fantasma surgiria depois.
    @Test func codexSessionEndCancelaParadaAgendada() async {
        let c = Coordenador(esperaAteParada: .milliseconds(20))
        _ = await c.receber(envelope("Stop", sessao: "s1", produto: .codex))
        _ = await c.receber(envelope("SessionEnd", sessao: "s1", motivo: "other", produto: .codex))
        _ = await c.receber(envelope("Stop", sessao: "s2", produto: .codex))
        let lista = await aguardar(c, codexParado(sessao: "s2"))
        #expect(!lista.contains { $0.sessao == "s1" })
    }

    /// Dois `Stop` seguidos: um só "ficou parada" (o segundo troca o agendamento, não soma).
    /// O `Stop` de `s2` só sai depois do primeiro sinal de `s1`: dois relógios iguais não garantem a ordem.
    @Test func codexStopRepetidoDisparaUmaVez() async {
        let c = Coordenador(esperaAteParada: .milliseconds(20))
        _ = await c.receber(envelope("Stop", sessao: "s1", produto: .codex))
        _ = await c.receber(envelope("Stop", sessao: "s1", produto: .codex))
        var paradas: [SinalDoClaude] = []
        for await sinal in c.sinais {
            if case .ficouParada = sinal { paradas.append(sinal) }
            if sinal == .ficouParada(sessao: "s1"), paradas.count == 1 {
                _ = await c.receber(envelope("Stop", sessao: "s2", produto: .codex))
            }
            if sinal == .ficouParada(sessao: "s2") { break }
        }
        #expect(paradas == [.ficouParada(sessao: "s1"), .ficouParada(sessao: "s2")])
    }

    // MARK: - Pergunta do Codex (INA-F41)

    private func perguntaDoCodex(sessao: String = "s1", produto: Produto? = .codex) -> Envelope {
        envelope(
            "PostToolUse", sessao: sessao, ferramenta: "request_user_input_async",
            entrada: .objeto(["questions": .lista([.objeto(["title": .texto("A ou B?"), "options": .lista([.texto("A"), .texto("B")])])])]),
            resposta: .texto("{\"accepted\":true}"), produto: produto)
    }

    @Test func codexPerguntaViraCartaoSemEsperar() async {
        let c = Coordenador()
        #expect(await c.receber(perguntaDoCodex()) == .semDecisao)
        let lista = await c.pendencias
        #expect(lista.map(\.tipo) == [.pergunta])
        #expect(lista.first?.produto == .codex)
    }

    @Test func claudeComMesmaFerramentaNaoViraCartao() async {
        #expect(await entregar(Coordenador(), perguntaDoCodex(produto: nil)).isEmpty)
    }

    /// A resposta do operador volta ao Codex como mensagem nova (`UserPromptSubmit`).
    @Test func codexPerguntaSaiNoPrompt() async {
        #expect(await entregar(Coordenador(), perguntaDoCodex(), envelope("UserPromptSubmit", produto: .codex)).isEmpty)
    }

    /// O Codex segue trabalhando e encerra o turno enquanto a pergunta espera no app.
    @Test func codexPerguntaNaoSaiNoStopNemNaFerramentaSeguinte() async {
        let lista = await entregar(
            Coordenador(), perguntaDoCodex(), envelope("PostToolUse", ferramenta: "Bash", produto: .codex),
            envelope("Stop", produto: .codex))
        #expect(lista.map(\.tipo) == [.pergunta])
    }

    @Test func codexPerguntaSaiNoFimENaInterrupcao() async {
        let lista = await entregar(
            Coordenador(), perguntaDoCodex(sessao: "s1"), perguntaDoCodex(sessao: "s2"),
            envelope("SessionEnd", sessao: "s1", motivo: "other", produto: .codex),
            envelope("Interrupt", sessao: "s2", produto: .codex))
        #expect(lista.isEmpty)
    }

    /// Com a pergunta na ilha, o "Esperando você" da mesma sessão repetiria o aviso.
    @Test func codexPerguntaAbertaNaoGeraParada() async {
        let c = Coordenador(esperaAteParada: .milliseconds(20))
        _ = await c.receber(perguntaDoCodex(sessao: "s1"))
        _ = await c.receber(envelope("Stop", sessao: "s1", produto: .codex))
        for await sinal in c.sinais where sinal == .ficouParada(sessao: "s1") { break }
        #expect(await c.pendencias.map(\.tipo) == [.pergunta])
    }

    @Test func codexInterruptFechaPedido() async {
        let c = Coordenador()
        let pedido = envelope("PermissionRequest", ferramenta: "Bash", produto: .codex)
        let tarefa = Task { await c.receber(pedido) }
        _ = await aguardar(c) { $0.contains { $0.id == pedido.id } }
        _ = await c.receber(envelope("Interrupt", produto: .codex))
        #expect(await tarefa.value == .semDecisao)
        #expect(await c.pendencias.isEmpty)
    }

    @Test func codexPostToolUseTiraPedidoSolto() async {
        let c = Coordenador()
        let pedido = envelope("PermissionRequest", ferramenta: "Bash", produto: .codex)
        let tarefa = Task { await c.receber(pedido) }
        _ = await aguardar(c) { $0.contains { $0.id == pedido.id } }
        await c.soltar(pedido.id)
        _ = await tarefa.value
        #expect(await c.pendencias.count == 1)
        _ = await c.receber(envelope("PostToolUse", ferramenta: "Bash", produto: .codex))
        #expect(await c.pendencias.isEmpty)
    }

    @Test func codexSessionEndOtherLimpa() async {
        let c = Coordenador(esperaAteParada: .milliseconds(20))
        _ = await c.receber(envelope("Stop", produto: .codex))
        _ = await aguardar(c, codexParado(sessao: "s1"))
        _ = await c.receber(envelope("SessionEnd", motivo: "other", produto: .codex))
        #expect(await c.pendencias.isEmpty)
    }

    @Test func codexSessionEndOtherEmiteSinal() async {
        let c = Coordenador()
        _ = await c.receber(envelope("SessionEnd", motivo: "other", produto: .codex))
        #expect(await proximosSinais(c, 1) == [.sessaoTerminou(sessao: "s1")])
    }
}

@Suite(.timeLimit(.minutes(1))) struct CoordenadorTravadaTests {
    private func coordenador(_ relogio: Relogio) -> Coordenador {
        Coordenador(relogio: { relogio.agora })
    }

    private func travadas(_ c: Coordenador) async -> [Pendencia] {
        await c.pendencias.filter { $0.tipo == .sessaoTravada }
    }

    /// Prompt em 0 e uma ferramenta em 10: a sessão fica em turno, em silêncio.
    private func comecarTurno(_ c: Coordenador, _ relogio: Relogio) async {
        relogio.ir(para: 0)
        _ = await c.receber(envelope("UserPromptSubmit"))
        relogio.ir(para: 5)
        _ = await c.receber(envelope("PreToolUse", ferramenta: "Bash"))
        relogio.ir(para: 10)
        _ = await c.receber(envelope("PostToolUse", ferramenta: "Bash"))
    }

    @Test func silencioViraCartaoTravada() async {
        let relogio = Relogio()
        let c = coordenador(relogio)
        await comecarTurno(c, relogio)
        relogio.ir(para: 611)
        await c.verificarTravamentos()
        let lista = await travadas(c)
        #expect(lista.count == 1)
        #expect(lista.first?.motivoDoTravamento == .semProgresso(minutos: 10))
    }

    @Test func turnoDeSessaoQueSumiuSaiDoHumorEDaVigia() async {
        let relogio = Relogio()
        let c = Coordenador(
            limitesDeTravamento: LimitesDeTravamento(silencio: 10, abandono: 100), relogio: { relogio.agora })
        relogio.ir(para: 0)
        _ = await c.receber(envelope("UserPromptSubmit"))
        _ = await c.receber(
            envelope(
                "PreToolUse", ferramenta: "Bash",
                entrada: .objeto(["command": .texto("x"), "timeout": .numero(1000)])))
        relogio.ir(para: 80)
        await c.verificarTravamentos()
        #expect(await travadas(c).count == 1)
        relogio.ir(para: 200)
        await c.verificarTravamentos()
        #expect(await travadas(c).isEmpty)
        var lidos: [SinalDoClaude] = []
        for await sinal in c.sinais {
            lidos.append(sinal)
            if sinal == .turnoSumiu(sessao: "s1") { break }
        }
        #expect(lidos.last == .turnoSumiu(sessao: "s1"))
    }

    @Test func eventoNovoTiraOCartaoDeSilencio() async {
        let relogio = Relogio()
        let c = coordenador(relogio)
        await comecarTurno(c, relogio)
        relogio.ir(para: 611)
        await c.verificarTravamentos()
        _ = await c.receber(envelope("PostToolUse", ferramenta: "Bash"))
        #expect(await travadas(c).isEmpty)
    }

    @Test func lacoViraCartaoNaHora() async {
        let relogio = Relogio()
        let c = coordenador(relogio)
        _ = await c.receber(envelope("UserPromptSubmit"))
        for i in 0..<5 {
            relogio.ir(para: Double(i) * 10)
            _ = await c.receber(envelope("PreToolUse", ferramenta: "Bash", entrada: comando("ls")))
            _ = await c.receber(envelope("PostToolUse", ferramenta: "Bash", entrada: comando("ls")))
            _ = await c.receber(envelope("PostToolBatch"))
        }
        let lista = await travadas(c)
        #expect(lista.count == 1)
        #expect(lista.first?.motivoDoTravamento == .mesmaAcao(ferramenta: "Bash", vezes: 5))
    }

    @Test func pedidoAbertoSeguraOCartao() async {
        let relogio = Relogio()
        let c = coordenador(relogio)
        _ = await c.receber(envelope("UserPromptSubmit"))
        let pedido = envelope("PermissionRequest", ferramenta: "Bash")
        let tarefa = Task { await c.receber(pedido) }
        _ = await aguardar(c) { $0.count == 1 }
        relogio.ir(para: 1200)
        await c.verificarTravamentos()
        #expect(await c.pendencias.map(\.tipo) == [.permissao])
        await c.decidir(pedido.id, .permitir)
        _ = await tarefa.value
    }

    @Test func ignorarSilenciaAteOProximoPrompt() async {
        let relogio = Relogio()
        let c = coordenador(relogio)
        await comecarTurno(c, relogio)
        relogio.ir(para: 611)
        await c.verificarTravamentos()
        let id = await travadas(c).first?.id
        #expect(id != nil)
        await c.decidir(id ?? UUID(), .semDecisao)
        #expect(await c.pendencias.isEmpty)
        relogio.ir(para: 2611)
        await c.verificarTravamentos()
        #expect(await c.pendencias.isEmpty)
        _ = await c.receber(envelope("UserPromptSubmit"))
        relogio.ir(para: 3300)
        await c.verificarTravamentos()
        #expect(await travadas(c).count == 1)
    }

    @Test func perguntaPeloPreToolUseSemMatcherNaoDuplica() async {
        let c = Coordenador()
        let pergunta = envelope("PreToolUse", ferramenta: "AskUserQuestion")
        let tarefa = Task { await c.receber(pergunta) }
        _ = await aguardar(c) { $0.count == 1 }
        #expect(await c.pendencias.map(\.tipo) == [.pergunta])
        await c.decidir(pergunta.id, .semDecisao)
        _ = await tarefa.value
    }

    @Test func ferramentaComumNaoCriaPendencia() async {
        let c = Coordenador()
        let lista = await entregar(
            c, envelope("PreToolUse", ferramenta: "Bash", entrada: comando("ls")),
            envelope("PostToolUse", ferramenta: "Bash", entrada: comando("ls")))
        #expect(lista.isEmpty)
    }
}

/// Pedido "Assumir o controle da tela?" do app Claude (INA-F69): só `PreToolUse` e `PostToolUse` chegam.
@Suite(.timeLimit(.minutes(1))) struct PedidoNoAppTests {
    private let controle = "mcp__computer-use__request_full_control"

    private func pedido(_ nome: String, sessao: String = "s1", id: String = "toolu_1", produto: Produto? = nil) -> Envelope {
        envelope(nome, sessao: sessao, ferramenta: controle, entrada: .objeto([:]), produto: produto, idDaFerramenta: id)
    }

    private func temPedido(_ sessao: String) -> @Sendable ([Pendencia]) -> Bool {
        { lista in lista.contains { $0.tipo == .pedidoNoApp && $0.sessao == sessao } }
    }

    @Test func preToolUseCriaCartaoEPostToolUseDaMesmaChamadaTira() async {
        let c = Coordenador(esperaAtePedidoNoApp: .milliseconds(20))
        _ = await c.receber(pedido("PreToolUse"))
        let lista = await aguardar(c, temPedido("s1"))
        #expect(lista.count == 1)
        _ = await c.receber(pedido("PostToolUse", id: "toolu_outro"))
        #expect(await c.pendencias.count == 1)
        _ = await c.receber(pedido("PostToolUse"))
        #expect(await c.pendencias.isEmpty)
    }

    /// Chamada já aprovada na sessão volta na hora: nada de cartão piscando. `s2` é o controle de tempo.
    @Test func respostaDentroDaEsperaNaoCriaCartao() async {
        let c = Coordenador(esperaAtePedidoNoApp: .milliseconds(20))
        _ = await c.receber(pedido("PreToolUse"))
        _ = await c.receber(pedido("PostToolUse"))
        _ = await c.receber(pedido("PreToolUse", sessao: "s2", id: "toolu_2"))
        let lista = await aguardar(c, temPedido("s2"))
        #expect(lista.map(\.sessao) == ["s2"])
    }

    @Test func fimDoTurnoTira() async {
        let c = Coordenador(esperaAtePedidoNoApp: .milliseconds(20))
        _ = await c.receber(pedido("PreToolUse"))
        _ = await aguardar(c, temPedido("s1"))
        _ = await c.receber(envelope("Stop"))
        #expect(await c.pendencias.isEmpty)
    }

    @Test func codexNaoCria() async {
        let c = Coordenador(esperaAtePedidoNoApp: .milliseconds(20))
        _ = await c.receber(pedido("PreToolUse", produto: .codex))
        _ = await c.receber(pedido("PreToolUse", sessao: "s2", id: "toolu_2"))
        let lista = await aguardar(c, temPedido("s2"))
        #expect(lista.map(\.sessao) == ["s2"])
    }
}
