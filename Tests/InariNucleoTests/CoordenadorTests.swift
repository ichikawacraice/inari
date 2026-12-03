import Foundation
import Testing
@testable import InariNucleo

private func envelope(
    _ nome: String, sessao: String = "s1", pasta: String = "/tmp/projeto",
    ferramenta: String? = nil, tipoDeAviso: String? = nil, motivo: String? = nil
) -> Envelope {
    Envelope(
        id: UUID(),
        evento: EventoDeHook(
            nome: nome, sessao: sessao, pasta: pasta, ferramenta: ferramenta,
            tipoDeAviso: tipoDeAviso, motivo: motivo))
}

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

    @Test func expiraSemDecisao() async {
        let c = Coordenador(esperaMaxima: .milliseconds(50))
        let d = await c.receber(envelope("PermissionRequest", ferramenta: "Bash"))
        #expect(d == .semDecisao)
        #expect(await c.pendencias.isEmpty)
    }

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

    @Test func esperaMaximaPadraoMenorQueADoHook() {
        #expect(Coordenador.esperaMaximaPadrao == .seconds(115))
    }
}
