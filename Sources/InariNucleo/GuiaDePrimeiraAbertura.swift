/// Passos do guia de primeira abertura, na ordem em que aparecem (INA-F95).
public enum PassoDoGuia: Int, CaseIterable, Sendable {
    case boasVindas, hooks, permissoes, basico, pronto

    public var proximo: PassoDoGuia? { PassoDoGuia(rawValue: rawValue + 1) }
    public var anterior: PassoDoGuia? { PassoDoGuia(rawValue: rawValue - 1) }
    /// Posição de 1 a 5, para "Passo 2 de 5".
    public var numero: Int { rawValue + 1 }
}

/// O guia abre só no app limpo: nunca visto e sem hooks do Inari no `settings.json`.
public func deveAbrirGuia(guiaVisto: Bool, temHooks: Bool) -> Bool {
    !guiaVisto && !temHooks
}
