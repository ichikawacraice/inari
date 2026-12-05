import Foundation

public enum Decisao: Codable, Sendable, Equatable {
    case permitir
    /// Permite e grava a regra nas regras locais do projeto (INA-F48).
    case permitirSempre(regras: [RegraDePermissao])
    case negar(mensagem: String)
    case responder(respostas: [String: String])
    case semDecisao
}

/// JSON de stdout do hook para a decisão, ou `nil` quando nada deve ser escrito
/// (o Claude Code segue com o aviso nativo).
public func saidaDoHook(para evento: EventoDeHook, decisao: Decisao, produto: Produto = .claude) -> Data? {
    guard evento.esperaResposta else { return nil }
    let saida: [String: Any]
    switch (evento.nome, decisao) {
    case ("PermissionRequest", .permitir):
        saida = permissao(["behavior": "allow"])
    case ("PermissionRequest", .permitirSempre(let regras)):
        // Confere de novo: só grava a regra que o hook mesmo calcularia, senão libera sem gravar.
        guard regraParaSempre(de: evento, produto: produto)?.regras == regras else {
            saida = permissao(["behavior": "allow"])
            break
        }
        let lista: [[String: Any]] = regras.map { r in
            var regra: [String: Any] = ["toolName": r.ferramenta]
            if let c = r.conteudo { regra["ruleContent"] = c }
            return regra
        }
        saida = permissao([
            "behavior": "allow",
            "updatedPermissions": [[
                "type": "addRules", "behavior": "allow", "destination": "localSettings", "rules": lista,
            ] as [String: Any]],
        ])
    case ("PermissionRequest", .negar(let mensagem)):
        saida = permissao(["behavior": "deny", "message": mensagem])
    case ("PreToolUse", .responder(let respostas)) where evento.ferramenta == "AskUserQuestion":
        guard case .objeto(let o)? = evento.entrada,
              case .lista(let perguntas)? = o["questions"], !perguntas.isEmpty,
              !respostas.isEmpty else { return nil }
        let textos = Set(perguntas.compactMap { p -> String? in
            if case .objeto(let q) = p, case .texto(let t)? = q["question"] { return t }
            return nil
        })
        guard respostas.keys.allSatisfy(textos.contains) else { return nil }
        var entrada: [String: Any] = [:]
        for (k, v) in o { entrada[k] = v.comoObjeto }
        entrada["answers"] = respostas
        saida = ["hookSpecificOutput": [
            "hookEventName": "PreToolUse",
            "permissionDecision": "allow",
            "updatedInput": entrada,
        ] as [String: Any]]
    default:
        return nil
    }
    return try? JSONSerialization.data(withJSONObject: saida, options: [.withoutEscapingSlashes, .sortedKeys])
}

private func permissao(_ decisao: [String: Any]) -> [String: Any] {
    ["hookSpecificOutput": ["hookEventName": "PermissionRequest", "decision": decisao] as [String: Any]]
}

private extension ValorJSON {
    var comoObjeto: Any {
        switch self {
        case .nulo: NSNull()
        case .booleano(let b): b
        case .numero(let n): n
        case .texto(let t): t
        case .lista(let l): l.map(\.comoObjeto)
        case .objeto(let o): o.mapValues(\.comoObjeto)
        }
    }
}
