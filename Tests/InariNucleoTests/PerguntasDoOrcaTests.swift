import Foundation
import Testing
@testable import InariNucleo

@Suite struct PerguntasDoOrcaTests {
    private let agora = Date(timeIntervalSince1970: 1_800_000_000)

    private func agente(state: String = "done", kind: String = "chat", msg: String? = nil, ha: TimeInterval = 60) -> AgenteDoOrca {
        AgenteDoOrca(
            orcaSessionId: "abc", kind: kind, agent: "claude", state: state, title: "Inari", workspace: "inari",
            repo: "inari", lastAssistantMessage: msg, updatedAt: (agora.timeIntervalSince1970 - ha) * 1000)
    }

    @Test func lêALista() throws {
        let json = #"{"id":"x","ok":true,"result":{"agents":[{"orcaSessionId":"a","kind":"chat","agent":"codex","state":"done","title":"T","lastAssistantMessage":null,"updatedAt":1797379903274,"paneKey":"p"}]}}"#
        let lista = try #require(agentesDoOrca(Data(json.utf8)))
        #expect(lista.map(\.orcaSessionId) == ["a"])
        #expect(agentesDoOrca(Data(#"{"ok":false}"#.utf8)) == nil)
    }

    @Test func lêAÚltimaMensagemDoAssistente() {
        let json = #"{"ok":true,"result":{"entries":[{"kind":"message","role":"assistant","text":"um"},{"kind":"tool","name":"Bash"},{"kind":"message","role":"user","text":"eu"},{"kind":"message","role":"assistant","text":"dois"},{"kind":"tool","name":"Read"}]}}"#
        #expect(ultimaMensagemDoOrca(Data(json.utf8)) == "dois")
    }

    @Test func perguntaMarcadaTrazTítuloERecomendação() throws {
        let msg = """
        Fiz isto.

        ---

        > **❓ Q1 · para quem é o Inari**
        > - **O caso:** muda a primeira tela.
        > - **Recomendo:** quem usa agentes — porque é você.
        """
        let t = try #require(trechoDaPergunta(msg))
        #expect(t.titulo == "Q1 · para quem é o Inari")
        #expect(t.recomendacao == "quem usa agentes — porque é você.")
        #expect(t.corpo.hasPrefix("Q1"))
        #expect(!t.corpo.contains("Fiz isto"))
    }

    @Test func perguntaSemMarcaNoFim() throws {
        let t = try #require(trechoDaPergunta("Pronto.\n\nQuer que eu abra o PR?\n\nOu se preferir, diga."))
        #expect(t.titulo == nil)
        #expect(t.corpo.hasPrefix("Quer que eu abra o PR?"))
        #expect(trechoDaPergunta("Feito.\n\nO teste passou.") == nil)
        #expect(trechoDaPergunta("Por quê? Porque sim.\n\nFeito.\n\nTudo certo.") == nil)
    }

    @Test func cartãoDeChatComPerguntaRespondePorTexto() throws {
        let c = try #require(cartaoDoOrca(agente(), mensagem: "Sigo com a opção B?", agora: agora))
        #expect(c.origem == origemDoOrca)
        #expect(c.resposta == .texto(padrao: nil))
        #expect(c.projeto == "inari")
        // Sem recomendação, o Enter não tem o que seguir.
        #expect(respostaDaRecomendacao(c) == nil)
    }

    @Test func quemNãoEsperaNãoViraCartão() {
        #expect(cartaoDoOrca(agente(state: "working"), mensagem: "Sigo?", agora: agora) == nil)
        #expect(cartaoDoOrca(agente(), mensagem: "Feito.", agora: agora) == nil)
        #expect(cartaoDoOrca(agente(ha: janelaDoOrca + 1), mensagem: "Sigo?", agora: agora) == nil)
    }

    @Test func bloqueadoETerminalSóAvisam() throws {
        #expect(try #require(cartaoDoOrca(agente(state: "blocked"), mensagem: nil, agora: agora)).resposta == .aviso)
        #expect(try #require(cartaoDoOrca(agente(kind: "terminal"), mensagem: "Sigo?", agora: agora)).resposta == .aviso)
    }

    @Test func outroTurnoÉOutroCartão() {
        #expect(agente(ha: 10).idDoCartao != agente(ha: 20).idDoCartao)
    }

    @Test func sessõesPorProjetoComAQueEsperaPrimeiro() {
        func a(_ id: String, _ state: String, repo: String?, ha: TimeInterval) -> AgenteDoOrca {
            AgenteDoOrca(
                orcaSessionId: id, kind: "chat", agent: nil, state: state, title: id, workspace: "ws",
                repo: repo, lastAssistantMessage: nil, updatedAt: (agora.timeIntervalSince1970 - ha) * 1000)
        }
        let grupos = gruposDoOrca([
            a("velha", "done", repo: "inari", ha: 2 * 86400),
            a("feita", "done", repo: "inari", ha: 60),
            a("roda", "working", repo: "inari", ha: 600),
            a("trava", "blocked", repo: "squad", ha: 9000),
            a("solta", "done", repo: nil, ha: 10),
        ], agora: agora)
        #expect(grupos.map(\.projeto) == ["squad", "inari", "ws"])
        #expect(grupos[1].agentes.map(\.orcaSessionId) == ["roda", "feita"])
    }

    @Test func leituraTrazOEstadoDoTranscriptEPulaFalaSóDeFerramenta() throws {
        let json = #"{"ok":true,"result":{"state":"done","entries":[{"kind":"message","role":"assistant","text":"fim"},{"kind":"message","role":"assistant","text":"","tools":[{"name":"Bash"}]}]}}"#
        let l = try #require(leituraDoOrca(Data(json.utf8)))
        #expect(l == LeituraDoAgente(estado: "done", mensagem: "fim"))
        // Terminal fechado que o `list` ainda diz `blocked`: corrigido para `done` e sem pergunta, sem cartão.
        #expect(cartaoDoOrca(agente(state: "blocked", kind: "terminal").comEstado("done"), mensagem: "fim", agora: agora) == nil)
    }

    @Test func esperandoMostraAPerguntaEARecomendação() throws {
        let msg = "Posso apagar a pasta?\n\n**Recomendo:** sim — porque é cópia."
        let c = try #require(cartaoDoOrca(agente(state: "blocked", kind: "terminal"), mensagem: msg, agora: agora))
        #expect(c.resposta == .aviso)
        #expect(c.corpo.contains("Posso apagar a pasta?"))
        #expect(c.recomendacao == "sim — porque é cópia.")
    }

    @Test func destinosDaAgendaSóChatsEUmWorkspacePorVez() {
        func a(_ id: String, _ kind: String, wt: String?, ha: TimeInterval, agent: String? = "claude") -> AgenteDoOrca {
            AgenteDoOrca(
                orcaSessionId: id, kind: kind, agent: agent, state: "done", title: id, workspace: "ws-\(wt ?? "")",
                repo: "inari", lastAssistantMessage: nil, updatedAt: (agora.timeIntervalSince1970 - ha) * 1000,
                worktreeId: wt)
        }
        let d = destinosDoOrca([
            a("velho", "chat", wt: "r::/a", ha: 900),
            a("term", "terminal", wt: "r::/b", ha: 10, agent: "codex"),
            a("novo", "chat", wt: "r::/a", ha: 60),
            a("--x", "chat", wt: nil, ha: 5),
        ])
        #expect(d.chats.map(\.orcaSessionId) == ["novo", "velho"])
        #expect(d.pastas.map(\.id) == ["r::/b", "r::/a"])
        #expect(d.pastas[0].agente == "codex")
        #expect(d.pastas[1].nome == "inari · ws-r::/a")
    }

    @Test func agendaRecusaDestinoDoOrcaQueViraOpção() {
        var agenda = Agenda()
        let quando = QuandoDoPedido.hora(agora.addingTimeInterval(3600))
        func pedido(_ d: DestinoDoPedido) -> PedidoAgendado { PedidoAgendado(texto: "oi", destino: d, quando: quando, criadoEm: agora) }
        #expect(throws: RecusaDoAgendamento.destinoInvalido) { try agenda.agendar(pedido(.orca(sessao: "--help", titulo: "x")), agora: agora) }
        #expect(throws: RecusaDoAgendamento.destinoInvalido) {
            try agenda.agendar(pedido(.novaNoOrca(worktree: "r::/a", nome: "a", agente: "-x")), agora: agora)
        }
        #expect(throws: Never.self) { try agenda.agendar(pedido(.orca(sessao: "df09c2fe-8132", titulo: "x")), agora: agora) }
        #expect(throws: Never.self) {
            try agenda.agendar(pedido(.novaNoOrca(worktree: "r::/Users/x/a b", nome: "a", agente: "claude")), agora: agora)
        }
        #expect(agenda.pedidos.count == 2)
    }

    @Test func cadaPerguntaMarcadaViraUmCartãoComARecomendaçãoDela() {
        let msg = """
        Fiz a parte 1.

        ---

        > **❓ Q2 · migrar o banco agora?**
        > - **O caso:** a tabela cresce.
        > - **Recomendo:** migrar hoje — porque é pequena.

        > **❓ Q3 · apagar o branch velho?**
        > - **Recomendo:** apagar — porque já entrou.
        """
        let ps = perguntasDoOrca(agente(), mensagem: msg, agora: agora)
        #expect(ps.map(\.trecho?.referencia) == ["Q2 · migrar o banco agora?", "Q3 · apagar o branch velho?"])
        #expect(ps.map(\.cartao.recomendacao) == ["migrar hoje — porque é pequena.", "apagar — porque já entrou."])
        #expect(ps[1].cartao.id == ps[0].cartao.id + "-q1")
        #expect(!ps[1].cartao.corpo.contains("Q2"))
    }

    @Test func respostaCitaAPerguntaEARecomendaçãoSeguida() throws {
        let pt = TrechoDaPergunta(titulo: "Q3 · apagar?", corpo: "Q3 · apagar?", recomendacao: "apagar")
        #expect(respostaComReferencia("Yes, go with the recommendation.", trecho: pt, seguiu: true)
            == "Q3 · apagar?: sigo a sua recomendação — apagar")
        #expect(respostaComReferencia("não, espera", trecho: pt, seguiu: false) == "Q3 · apagar?: não, espera")
        let en = try #require(trechoDaPergunta("Delete the branch?\n\nRecommend: yes"))
        #expect(respostaComReferencia("ok", trecho: en, seguiu: true) == "Delete the branch?: go with your recommendation — yes")
    }

    @Test func marcaNoMeioDoTextoNãoÉPergunta() {
        let msg = """
        - [#116](x): resposta que cita a pergunta e um cartão por ❓.
        - Não testei: o cartão por ❓ numa pergunta real.

        ---

        > **❓ Q2 · Por onde seguir agora**
        > - **Recomendo:** Conexões — porque fecha o pedido.
        """
        let ps = perguntasDaMensagem(msg)
        #expect(ps.map(\.titulo) == ["Q2 · Por onde seguir agora"])
        #expect(perguntasDaMensagem("Feito: um cartão por ❓.\n\nTudo certo.").isEmpty)
    }
}
