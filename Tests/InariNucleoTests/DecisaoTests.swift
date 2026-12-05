import Foundation
import Testing
@testable import InariNucleo

@Suite struct DecisaoTests {
    func evento(_ json: String) throws -> EventoDeHook {
        try JSONDecoder().decode(EventoDeHook.self, from: Data(json.utf8))
    }

    func objeto(_ d: Data?) throws -> NSDictionary {
        let d = try #require(d)
        return try #require(try JSONSerialization.jsonObject(with: d) as? NSDictionary)
    }

    @Test func saidaPermitir() throws {
        let e = try evento(jsonPermissao)
        let esperado: NSDictionary = ["hookSpecificOutput": ["hookEventName": "PermissionRequest", "decision": ["behavior": "allow"]]]
        #expect(try objeto(saidaDoHook(para: e, decisao: .permitir)) == esperado)
    }

    @Test func saidaNegar() throws {
        let e = try evento(jsonPermissao)
        let esperado: NSDictionary = ["hookSpecificOutput": ["hookEventName": "PermissionRequest", "decision": ["behavior": "deny", "message": "Negado pelo operador no Inari"]]]
        #expect(try objeto(saidaDoHook(para: e, decisao: .negar(mensagem: "Negado pelo operador no Inari"))) == esperado)
    }

    @Test func saidaResponderPergunta() throws {
        let e = try evento(jsonPergunta)
        let o = try objeto(saidaDoHook(para: e, decisao: .responder(respostas: ["A ou B?": "A"])))
        let h = try #require(o["hookSpecificOutput"] as? NSDictionary)
        #expect(h["hookEventName"] as? String == "PreToolUse")
        #expect(h["permissionDecision"] as? String == "allow")
        let u = try #require(h["updatedInput"] as? NSDictionary)
        #expect(u["answers"] as? NSDictionary == ["A ou B?": "A"])
        let original = try #require(try JSONSerialization.jsonObject(with: Data(jsonPergunta.utf8)) as? NSDictionary)
        let toolInput = try #require(original["tool_input"] as? NSDictionary)
        #expect(u["questions"] as? NSArray == toolInput["questions"] as? NSArray)
        #expect(u.count == toolInput.count + 1)
    }

    @Test func semDecisaoNaoEscreve() throws {
        #expect(saidaDoHook(para: try evento(jsonPermissao), decisao: .semDecisao) == nil)
        #expect(saidaDoHook(para: try evento(jsonPergunta), decisao: .semDecisao) == nil)
    }

    @Test func permitirEmEventoQueNaoEsperaNaoEscreve() throws {
        let e = try evento(#"{"session_id":"s","cwd":"/x","hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{}}"#)
        #expect(saidaDoHook(para: e, decisao: .permitir) == nil)
        #expect(saidaDoHook(para: e, decisao: .negar(mensagem: "x")) == nil)
        #expect(saidaDoHook(para: e, decisao: .responder(respostas: [:])) == nil)
    }

    @Test func responderEmPermissaoNaoEscreve() throws {
        #expect(saidaDoHook(para: try evento(jsonPermissao), decisao: .responder(respostas: ["a": "b"])) == nil)
    }

    @Test func permitirOuNegarPerguntaNaoEscreve() throws {
        let e = try evento(jsonPergunta)
        #expect(saidaDoHook(para: e, decisao: .negar(mensagem: "x")) == nil)
        #expect(saidaDoHook(para: e, decisao: .permitir) == nil)
    }

    @Test func decisaoFazIdaEVolta() throws {
        let sempre = Decisao.permitirSempre(regras: [RegraDePermissao(ferramenta: "Bash", conteudo: "swift test *"), RegraDePermissao(ferramenta: "mcp__x__y", conteudo: nil)])
        for d in [Decisao.permitir, .negar(mensagem: "n"), .responder(respostas: ["a": "b"]), .semDecisao, sempre] {
            #expect(try JSONDecoder().decode(Decisao.self, from: JSONEncoder().encode(d)) == d)
        }
    }

    @Test func permissaoDePerguntaNaoEscreve() throws {
        let e = try evento(#"{"session_id":"s","cwd":"/x","hook_event_name":"PermissionRequest","tool_name":"AskUserQuestion","tool_input":{"questions":[{"question":"A ou B?"}]}}"#)
        #expect(e.esperaResposta == false)
        #expect(saidaDoHook(para: e, decisao: .permitir) == nil)
        #expect(saidaDoHook(para: e, decisao: .negar(mensagem: "x")) == nil)
        #expect(saidaDoHook(para: e, decisao: .responder(respostas: ["A ou B?": "A"])) == nil)
    }

    @Test func responderInvalidoNaoEscreve() throws {
        let e = try evento(jsonPergunta)
        #expect(saidaDoHook(para: e, decisao: .responder(respostas: [:])) == nil)
        #expect(saidaDoHook(para: e, decisao: .responder(respostas: ["Outra?": "A"])) == nil)
        #expect(saidaDoHook(para: e, decisao: .responder(respostas: ["A ou B?": "A", "Outra?": "B"])) == nil)
        let semEntrada = try evento(#"{"session_id":"s","cwd":"/x","hook_event_name":"PreToolUse","tool_name":"AskUserQuestion"}"#)
        #expect(saidaDoHook(para: semEntrada, decisao: .responder(respostas: ["A ou B?": "A"])) == nil)
        let vazia = try evento(#"{"session_id":"s","cwd":"/x","hook_event_name":"PreToolUse","tool_name":"AskUserQuestion","tool_input":{"questions":[]}}"#)
        #expect(saidaDoHook(para: vazia, decisao: .responder(respostas: ["A ou B?": "A"])) == nil)
        let naoLista = try evento(#"{"session_id":"s","cwd":"/x","hook_event_name":"PreToolUse","tool_name":"AskUserQuestion","tool_input":{"questions":"x"}}"#)
        #expect(saidaDoHook(para: naoLista, decisao: .responder(respostas: ["A ou B?": "A"])) == nil)
    }

    // Evento medido: `swift test --help | head -1` com a sugestão do Claude Code.
    var jsonBashComSugestao: String {
        #"{"session_id":"s","cwd":"/p","hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":"swift test --help | head -1"},"permission_suggestions":[{"type":"addRules","rules":[{"toolName":"Bash","ruleContent":"swift test *"}],"behavior":"allow","destination":"localSettings"}]}"#
    }

    @Test func permitirSempreEscreveRegra() throws {
        let e = try evento(jsonBashComSugestao)
        let d = Decisao.permitirSempre(regras: [RegraDePermissao(ferramenta: "Bash", conteudo: "swift test *")])
        let dados = try #require(saidaDoHook(para: e, decisao: d))
        let esperado = #"{"hookSpecificOutput":{"decision":{"behavior":"allow","updatedPermissions":[{"behavior":"allow","destination":"localSettings","rules":[{"ruleContent":"swift test *","toolName":"Bash"}],"type":"addRules"}]},"hookEventName":"PermissionRequest"}}"#
        #expect(String(decoding: dados, as: UTF8.self) == esperado)
    }

    @Test func permitirSempreMcpOmiteRuleContent() throws {
        let e = try evento(#"{"session_id":"s","cwd":"/p","hook_event_name":"PermissionRequest","tool_name":"mcp__x__y","tool_input":{}}"#)
        let d = Decisao.permitirSempre(regras: [RegraDePermissao(ferramenta: "mcp__x__y", conteudo: nil)])
        let dados = try #require(saidaDoHook(para: e, decisao: d))
        let esperado = #"{"hookSpecificOutput":{"decision":{"behavior":"allow","updatedPermissions":[{"behavior":"allow","destination":"localSettings","rules":[{"toolName":"mcp__x__y"}],"type":"addRules"}]},"hookEventName":"PermissionRequest"}}"#
        #expect(String(decoding: dados, as: UTF8.self) == esperado)
    }

    @Test func permitirSempreComRegraDivergente() throws {
        let e = try evento(jsonBashComSugestao)
        let d = Decisao.permitirSempre(regras: [RegraDePermissao(ferramenta: "Bash", conteudo: "ls *")])
        #expect(try objeto(saidaDoHook(para: e, decisao: d)) == objeto(saidaDoHook(para: e, decisao: .permitir)))
    }

    @Test func permitirSempreNoCodex() throws {
        let e = try evento(jsonBashComSugestao)
        let d = Decisao.permitirSempre(regras: [RegraDePermissao(ferramenta: "Bash", conteudo: "swift test *")])
        #expect(try objeto(saidaDoHook(para: e, decisao: d, produto: .codex)) == objeto(saidaDoHook(para: e, decisao: .permitir)))
    }
}
