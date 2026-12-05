import Foundation

/// Algo que pede a atenção do operador: um cartão na caixa.
public struct Pendencia: Identifiable, Sendable, Equatable {
    public enum Tipo: Sendable, Equatable {
        case permissao, pergunta, sessaoParada, turnoFalhou
        /// Sessão que propõe outra (`start_session`): `PreToolUse` = oferta (`offer`), `PostToolUse` = iniciativa própria.
        case sessaoSugerida
        /// Sessão em turno que parece travada ou em laço (INA-F51).
        case sessaoTravada
        /// Pedido que espera um clique num diálogo do próprio app do Claude, fora do sistema de permissões
        /// do Claude Code: hoje, o "Assumir o controle da tela?" do computer use (INA-F69).
        case pedidoNoApp
    }

    public var id: UUID
    public var tipo: Tipo
    public var sessao: String
    public var sessaoDoApp: String?
    /// Último componente de `pasta`.
    public var projeto: String
    public var pasta: String
    public var evento: EventoDeHook
    public var criadaEm: Date
    /// Só para quem espera resposta do operador (`permissao`, `pergunta`).
    public var expiraEm: Date?
    /// O hook já foi solto (prazo vencido ou "Abrir no Claude"): o pedido segue aberto no app do Claude
    /// e o cartão fica só como lembrete, sem Permitir/Negar.
    public var soltoNoApp: Bool
    /// Botão do app que o operador já escolheu no pedido de permissão (INA-F20): o hook foi aprovado e,
    /// quando o `PostToolUse` trouxer o `task_…`, o Inari aperta este botão no app.
    public var encomenda: BotaoDoApp? = nil
    /// De onde veio o aviso (INA-F41).
    public var produto: Produto
    /// Só para `sessaoTravada`: por que a vigia desconfiou.
    public var motivoDoTravamento: MotivoDeTravamento? = nil

    public init(
        id: UUID, tipo: Tipo, sessao: String, sessaoDoApp: String?, pasta: String,
        evento: EventoDeHook, criadaEm: Date, expiraEm: Date?, soltoNoApp: Bool = false,
        produto: Produto = .claude
    ) {
        self.produto = produto
        self.id = id
        self.tipo = tipo
        self.sessao = sessao
        self.sessaoDoApp = sessaoDoApp
        self.projeto = (pasta as NSString).lastPathComponent
        self.pasta = pasta
        self.evento = evento
        self.criadaEm = criadaEm
        self.expiraEm = expiraEm
        self.soltoNoApp = soltoNoApp
    }
}

/// Ferramenta que propõe uma sessão nova.
let ferramentaIniciarSessao = "mcp__ccd_session__start_session"
/// Ferramenta do computer use que abre o diálogo "Assumir o controle da tela?" do app (INA-F69).
let ferramentaControleDaTela = "mcp__computer-use__request_full_control"
/// Ferramenta que descarta uma proposta de sessão.
let ferramentaDispensarTarefa = "mcp__ccd_session__dismiss_task"

/// Proposta de sessão vista num evento de `start_session`.
public struct PropostaDeSessao: Sendable, Equatable {
    public var titulo: String
    /// `task_…` da proposta de iniciativa própria; `nil` na oferta.
    public var tarefa: String?
}

/// `PreToolUse` com `initiation` `offer` ou `PostToolUse` com `own_initiative` e `task_…` na resposta.
/// Qualquer outro caso (`user_asked`, sem `initiation`, resposta recusada) devolve `nil`.
public func propostaDeSessao(_ e: EventoDeHook) -> PropostaDeSessao? {
    guard e.ferramenta == ferramentaIniciarSessao,
        let titulo = campoTexto(e.entrada, "title"), let origem = campoTexto(e.entrada, "initiation")
    else { return nil }
    switch (e.nome, origem) {
    case ("PreToolUse", "offer"):
        return PropostaDeSessao(titulo: titulo, tarefa: nil)
    case ("PostToolUse", "own_initiative"):
        guard let tarefa = e.resposta.flatMap(tarefaNoTexto) else { return nil }
        return PropostaDeSessao(titulo: titulo, tarefa: tarefa)
    default:
        return nil
    }
}

/// Título do pedido de permissão de `start_session` com `initiation` `own_initiative`; `nil` nos outros.
public func pedidoDeSessaoPropria(_ e: EventoDeHook) -> String? {
    guard e.nome == "PermissionRequest", e.ferramenta == ferramentaIniciarSessao,
        campoTexto(e.entrada, "initiation") == "own_initiative"
    else { return nil }
    return campoTexto(e.entrada, "title")
}

/// Título da proposta, venha do pedido de permissão ou do `PostToolUse`.
public func tituloDaProposta(_ p: Pendencia) -> String? {
    propostaDeSessao(p.evento)?.titulo ?? pedidoDeSessaoPropria(p.evento)
}

func campoTexto(_ valor: ValorJSON?, _ chave: String) -> String? {
    if case .objeto(let o)? = valor, case .texto(let t)? = o[chave] { return t }
    return nil
}

/// Primeiro `task_[0-9a-f]+` em qualquer texto do valor (a resposta varia de forma).
private func tarefaNoTexto(_ valor: ValorJSON) -> String? {
    switch valor {
    case .texto(let t): return t.firstMatch(of: /task_[0-9a-f]+/).map { String($0.output) }
    case .lista(let l): return l.lazy.compactMap(tarefaNoTexto).first
    case .objeto(let o): return o.values.lazy.compactMap(tarefaNoTexto).first
    case .nulo, .booleano, .numero: return nil
    }
}
