/// Por que a ilha aberta vai fechar (INA-F70).
public enum MotivoDeFechar: Sendable, CaseIterable {
    /// Botão Recolher (chevron) ou toque que alterna a ilha.
    case recolher
    /// Atalho global com a ilha já com o teclado.
    case atalho
    /// Esc na ilha.
    case esc
    /// Clique em outro app.
    case cliqueFora
    /// Aberta sozinha, a lista esvaziou ("Fechar sozinha").
    case listaVazia
    /// A janela de configurações vai abrir e precisa do teclado.
    case configuracoes
}

/// Fixada, a ilha só fecha por gesto explícito de recolher; solta, qualquer motivo fecha.
public func fecha(por motivo: MotivoDeFechar, fixada: Bool) -> Bool {
    guard fixada else { return true }
    switch motivo {
    case .recolher, .atalho: return true
    case .esc, .cliqueFora, .listaVazia, .configuracoes: return false
    }
}
