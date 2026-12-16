import Foundation

/// Payload que o Claude Code entrega ao hook pelo stdin. Campos desconhecidos são ignorados.
public struct EventoDeHook: Codable, Sendable, Equatable {
    public var nome: String
    public var sessao: String
    public var pasta: String
    public var transcricao: String?
    public var modoDePermissao: String?
    public var ferramenta: String?
    public var entrada: ValorJSON?
    public var tipoDeAviso: String?
    public var mensagem: String?
    /// `reason` do `SessionEnd`. No app desktop, `other` = o app encerrou o processo ocioso (a sessão continua).
    public var motivo: String?
    /// `source` do `SessionStart`: startup, resume, clear ou compact.
    public var origem: String?
    /// `last_assistant_message` do `Stop`.
    public var ultimaMensagem: String?
    /// `agent_id`: presente quando quem chama a ferramenta é um subagente.
    public var agente: String?
    /// `tool_response` do `PostToolUse`: texto, lista de blocos ou objeto, conforme a ferramenta.
    public var resposta: ValorJSON?
    /// `permission_suggestions` do `PermissionRequest`: o que o Claude Code gravaria no "não perguntar de novo".
    public var sugestoes: ValorJSON?
    /// `error` do `StopFailure` (`rate_limit` = cota acabada, INA-F47) e do `PostToolUseFailure` (INA-F51).
    public var erro: String?
    /// `error_details` do `StopFailure`.
    public var detalhesDoErro: String?
    /// `tool_use_id`: identifica a chamada de ferramenta entre o `PreToolUse` e o `PostToolUse`.
    public var idDaFerramenta: String?
    /// `is_interrupt` do `PostToolUseFailure`: o operador interrompeu a ferramenta.
    public var interrompido: Bool?

    public init(
        nome: String, sessao: String, pasta: String, transcricao: String? = nil,
        modoDePermissao: String? = nil, ferramenta: String? = nil, entrada: ValorJSON? = nil,
        tipoDeAviso: String? = nil, mensagem: String? = nil,
        motivo: String? = nil, origem: String? = nil, ultimaMensagem: String? = nil, agente: String? = nil,
        resposta: ValorJSON? = nil, sugestoes: ValorJSON? = nil, erro: String? = nil, detalhesDoErro: String? = nil,
        idDaFerramenta: String? = nil, interrompido: Bool? = nil
    ) {
        self.nome = nome
        self.sessao = sessao
        self.pasta = pasta
        self.transcricao = transcricao
        self.modoDePermissao = modoDePermissao
        self.ferramenta = ferramenta
        self.entrada = entrada
        self.tipoDeAviso = tipoDeAviso
        self.mensagem = mensagem
        self.motivo = motivo
        self.origem = origem
        self.ultimaMensagem = ultimaMensagem
        self.agente = agente
        self.resposta = resposta
        self.sugestoes = sugestoes
        self.erro = erro
        self.detalhesDoErro = detalhesDoErro
        self.idDaFerramenta = idDaFerramenta
        self.interrompido = interrompido
    }

    enum CodingKeys: String, CodingKey {
        case nome = "hook_event_name"
        case sessao = "session_id"
        case pasta = "cwd"
        case transcricao = "transcript_path"
        case modoDePermissao = "permission_mode"
        case ferramenta = "tool_name"
        case entrada = "tool_input"
        case tipoDeAviso = "notification_type"
        case mensagem = "message"
        case motivo = "reason"
        case origem = "source"
        case ultimaMensagem = "last_assistant_message"
        case agente = "agent_id"
        case resposta = "tool_response"
        case sugestoes = "permission_suggestions"
        case erro = "error"
        case detalhesDoErro = "error_details"
        case idDaFerramenta = "tool_use_id"
        case interrompido = "is_interrupt"
    }

    /// Verdadeiro só quando o Claude Code fica esperando uma decisão do hook.
    public var esperaResposta: Bool {
        // Pergunta só se responde em PreToolUse; um "permitir" em PermissionRequest liberaria sem resposta.
        (nome == "PermissionRequest" && ferramenta != "AskUserQuestion")
            || (nome == "PreToolUse" && ferramenta == "AskUserQuestion")
    }
}

extension EventoDeHook {
    /// Pergunta do Codex ao operador (`request_user_input_async`, medido no 0.173): chega no `PostToolUse`,
    /// já aceita, e só se responde no app; a resposta volta como mensagem nova (INA-F41).
    var ehPerguntaDoCodex: Bool {
        nome == "PostToolUse" && (ferramenta?.hasPrefix("request_user_input") ?? false)
    }
}

extension Pendencia {
    /// Pergunta que o hook não espera: o cartão só lembra e leva ao app.
    public var ehPerguntaNoApp: Bool { tipo == .pergunta && evento.ehPerguntaDoCodex }
}

/// Evento mais identificação, o que vai pelo socket entre `inari-hook` e o app.
public struct Envelope: Codable, Sendable, Equatable {
    public var id: UUID
    public var evento: EventoDeHook
    public var sessaoDoApp: String?
    /// Quem chamou o hook. Ausente = Claude (hook instalado antes do Codex, INA-F41).
    public var produto: Produto?
    /// Hook disparado num terminal ou chat do Orca (`hookDentroDoOrca`). Ausente = hook antigo, fora do Orca.
    public var doOrca: Bool?

    public init(id: UUID, evento: EventoDeHook, sessaoDoApp: String? = nil, produto: Produto? = nil, doOrca: Bool? = nil) {
        self.id = id
        self.evento = evento
        self.sessaoDoApp = sessaoDoApp
        self.produto = produto
        self.doOrca = doOrca
    }

    public var produtoEfetivo: Produto { produto ?? .claude }
}

/// Monta o envelope do `inari-hook`. O produto vem do argumento (`inari-hook codex`), nunca do ambiente:
/// o Codex aberto dentro de uma sessão do Claude herda `CLAUDE_CODE_HOST_SESSION_ID` (medido, INA-F41).
public func envelopeDoHook(
    evento: EventoDeHook, argumentos: [String], ambiente: [String: String], id: UUID
) -> Envelope {
    let doOrca = hookDentroDoOrca(ambiente) ? true : nil
    if argumentos.dropFirst().first == Produto.codex.rawValue {
        return Envelope(id: id, evento: evento, sessaoDoApp: nil, produto: .codex, doOrca: doOrca)
    }
    return Envelope(id: id, evento: evento, sessaoDoApp: ambiente["CLAUDE_CODE_HOST_SESSION_ID"], doOrca: doOrca)
}
