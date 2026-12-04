import Foundation

/// Algo que pede a atenção do operador: um cartão na caixa.
public struct Pendencia: Identifiable, Sendable, Equatable {
    public enum Tipo: Sendable, Equatable {
        case permissao, pergunta, sessaoParada, turnoFalhou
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

    public init(
        id: UUID, tipo: Tipo, sessao: String, sessaoDoApp: String?, pasta: String,
        evento: EventoDeHook, criadaEm: Date, expiraEm: Date?, soltoNoApp: Bool = false
    ) {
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
