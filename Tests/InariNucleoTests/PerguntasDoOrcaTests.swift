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
}
