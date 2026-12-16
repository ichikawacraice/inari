import Foundation
import Testing
@testable import InariNucleo

let jsonPermissao = """
{"session_id":"6c012e98-52eb-4c74-96f4-b0a3ca43fa18","transcript_path":"/Users/x/.claude/projects/p/6c012e98.jsonl","cwd":"/Users/x/Developer/Projects/inari","scratchpad_dir":"/private/tmp/s","prompt_id":"c778b0f8","permission_mode":"default","effort":{"level":"low"},"hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":"touch experimentos/prova-e1.txt","description":"Create proof file"},"permission_suggestions":[{"type":"addRules","rules":[{"toolName":"Bash","ruleContent":"touch experimentos/prova-e1.txt"}],"behavior":"allow","destination":"localSettings"}]}
"""

@Suite struct EventoDeHookTests {
    @Test func decodificaPedidoDePermissao() throws {
        let e = try JSONDecoder().decode(EventoDeHook.self, from: Data(jsonPermissao.utf8))
        #expect(e.nome == "PermissionRequest")
        #expect(e.ferramenta == "Bash")
        #expect(e.sessao == "6c012e98-52eb-4c74-96f4-b0a3ca43fa18")
        #expect(e.modoDePermissao == "default")
        #expect(e.entrada == .objeto(["command": .texto("touch experimentos/prova-e1.txt"), "description": .texto("Create proof file")]))
        #expect(e.esperaResposta == true)
    }

    @Test func decodificaARespostaDaFerramenta() throws {
        let json = #"{"session_id":"s","cwd":"/x","hook_event_name":"PostToolUse","tool_name":"mcp__ccd_session__start_session","tool_response":[{"type":"text","text":"ok task_ab12"}]}"#
        let e = try JSONDecoder().decode(EventoDeHook.self, from: Data(json.utf8))
        #expect(e.resposta == .lista([.objeto(["type": .texto("text"), "text": .texto("ok task_ab12")])]))
    }

    @Test func eventoDecodificaCamposDeFalha() throws {
        let json = #"{"session_id":"s","cwd":"/x","hook_event_name":"PostToolUseFailure","tool_name":"Bash","tool_use_id":"toolu_1","error":"Command failed","is_interrupt":true}"#
        let e = try JSONDecoder().decode(EventoDeHook.self, from: Data(json.utf8))
        #expect(e.idDaFerramenta == "toolu_1")
        #expect(e.erro == "Command failed")
        #expect(e.interrompido == true)
    }

    @Test func preToolUseComumNaoEspera() throws {
        let json = #"{"session_id":"s","cwd":"/x","hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"ls"}}"#
        let e = try JSONDecoder().decode(EventoDeHook.self, from: Data(json.utf8))
        #expect(e.esperaResposta == false)
    }

    @Test func preToolUsePerguntaEspera() throws {
        let e = try JSONDecoder().decode(EventoDeHook.self, from: Data(jsonPergunta.utf8))
        #expect(e.esperaResposta == true)
    }

    @Test func faltaSessaoRecusa() {
        let json = #"{"cwd":"/x","hook_event_name":"Stop"}"#
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(EventoDeHook.self, from: Data(json.utf8))
        }
    }

    @Test func faltaPastaOuNomeRecusa() {
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(EventoDeHook.self, from: Data(#"{"session_id":"s","hook_event_name":"Stop"}"#.utf8))
        }
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(EventoDeHook.self, from: Data(#"{"session_id":"s","cwd":"/x"}"#.utf8))
        }
    }

    @Test func notificacaoLeTipoEMensagem() throws {
        let json = #"{"session_id":"s","cwd":"/x","hook_event_name":"Notification","notification_type":"idle_prompt","message":"oi"}"#
        let e = try JSONDecoder().decode(EventoDeHook.self, from: Data(json.utf8))
        #expect(e.tipoDeAviso == "idle_prompt")
        #expect(e.mensagem == "oi")
        #expect(e.esperaResposta == false)
    }

    @Test func envelopeFazIdaEVolta() throws {
        let e = try JSONDecoder().decode(EventoDeHook.self, from: Data(jsonPermissao.utf8))
        let env = Envelope(id: UUID(), evento: e, sessaoDoApp: "abc")
        let dados = try JSONEncoder().encode(env)
        #expect(try JSONDecoder().decode(Envelope.self, from: dados) == env)
        let obj = try JSONSerialization.jsonObject(with: JSONEncoder().encode(e)) as? [String: Any]
        #expect(obj?["hook_event_name"] as? String == "PermissionRequest")
        #expect(obj?["session_id"] as? String != nil)
    }

    @Test func fimDeSessaoEFimDeTurnoLemMotivoEUltimaMensagem() throws {
        // JSONs medidos no app desktop em 03/12 (Tarefa 0).
        let fim = try JSONDecoder().decode(EventoDeHook.self, from: Data(#"{"session_id":"s","cwd":"/p","hook_event_name":"SessionEnd","reason":"other"}"#.utf8))
        #expect(fim.motivo == "other")
        let stop = try JSONDecoder().decode(EventoDeHook.self, from: Data(#"{"session_id":"s","cwd":"/p","hook_event_name":"Stop","stop_hook_active":false,"last_assistant_message":"Fico esperando."}"#.utf8))
        #expect(stop.ultimaMensagem == "Fico esperando.")
        #expect(stop.esperaResposta == false)
    }

    @Test func valorJSONDistingueBoolEInteiro() throws {
        let v = try JSONDecoder().decode(ValorJSON.self, from: Data(#"{"a":true,"b":1,"c":2.5,"d":null,"e":[1,"x"]}"#.utf8))
        #expect(v == .objeto(["a": .booleano(true), "b": .numero(1), "c": .numero(2.5), "d": .nulo, "e": .lista([.numero(1), .texto("x")])]))
        let volta = try JSONDecoder().decode(ValorJSON.self, from: JSONEncoder().encode(v))
        #expect(volta == v)
    }
}

let jsonPergunta = """
{"session_id":"6c012e98-52eb-4c74-96f4-b0a3ca43fa18","transcript_path":"/x.jsonl","cwd":"/Users/x/Developer/Projects/inari","permission_mode":"default","hook_event_name":"PreToolUse","tool_name":"AskUserQuestion","tool_input":{"questions":[{"question":"A ou B?","header":"Escolha","options":[{"label":"A","description":"Opção A"},{"label":"B","description":"Opção B"}],"multiSelect":false}]},"tool_use_id":"toolu_01NfTVX7Pb8F9XAy7eLa1LGk"}
"""

@Suite struct ProdutoDoEnvelopeTests {
    @Test func envelopeSemProdutoEhClaude() throws {
        let json = #"{"id":"6C0B6F5E-1F7B-4C1E-9E58-3B7B7E0D3A11","evento":{"hook_event_name":"PermissionRequest","session_id":"s","cwd":"/pasta/do/projeto","tool_name":"Bash","tool_input":{"command":"ls"}},"sessaoDoApp":"local_x"}"#
        let e = try JSONDecoder().decode(Envelope.self, from: Data(json.utf8))
        #expect(e.produto == nil)
        #expect(e.produtoEfetivo == .claude)
    }

    @Test func hookDoCodexIgnoraSessaoDoClaude() {
        let evento = EventoDeHook(nome: "Stop", sessao: "s", pasta: "/x")
        let e = envelopeDoHook(
            evento: evento, argumentos: ["inari-hook", "codex"],
            ambiente: ["CLAUDE_CODE_HOST_SESSION_ID": "local_x"], id: UUID())
        #expect(e.produto == .codex)
        #expect(e.sessaoDoApp == nil)
    }

    @Test func hookSemArgumentoEhClaude() {
        let evento = EventoDeHook(nome: "Stop", sessao: "s", pasta: "/x")
        let e = envelopeDoHook(
            evento: evento, argumentos: ["inari-hook"],
            ambiente: ["CLAUDE_CODE_HOST_SESSION_ID": "local_x"], id: UUID())
        #expect(e.produto == nil)
        #expect(e.sessaoDoApp == "local_x")
    }

    @Test func hookDoOrcaMarcaOEnvelope() {
        let evento = EventoDeHook(nome: "Stop", sessao: "s", pasta: "/x")
        let terminal = envelopeDoHook(evento: evento, argumentos: ["inari-hook"], ambiente: ["ORCA_AGENT_HOOK_PORT": "51234"], id: UUID())
        let chat = envelopeDoHook(evento: evento, argumentos: ["inari-hook", "codex"], ambiente: ["ORCA_STRUCTURED_SESSION": "1"], id: UUID())
        let fora = envelopeDoHook(evento: evento, argumentos: ["inari-hook"], ambiente: ["ORCA_AGENT_HOOK_PORT": ""], id: UUID())
        #expect(terminal.doOrca == true)
        #expect(chat.doOrca == true)
        #expect(fora.doOrca == nil)
    }

    @Test func payloadDoCodexDecodifica() throws {
        let json = #"{"session_id":"01a242d3-0d65-7162-b1cc-b2421ff02c40","turn_id":"01a242d3-11f4","transcript_path":"/Users/x/.codex/sessions/2026/12/04/rollout-x.jsonl","cwd":"/tmp/proj","hook_event_name":"Stop","model":"gpt-6.2-sol","permission_mode":"bypassPermissions","stop_hook_active":false,"last_assistant_message":"Pronto."}"#
        let e = try JSONDecoder().decode(EventoDeHook.self, from: Data(json.utf8))
        #expect(e.nome == "Stop")
        #expect(e.ultimaMensagem == "Pronto.")
    }
}
