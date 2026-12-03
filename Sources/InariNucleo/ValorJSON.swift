import Foundation

/// JSON arbitrário (o `tool_input` varia por ferramenta e precisa voltar intacto).
public enum ValorJSON: Codable, Sendable, Equatable {
    case nulo
    case booleano(Bool)
    /// Inteiros acima de 2^53 perdem precisão. Só afeta o `updatedInput` da pergunta;
    /// o comando de permissão nunca é reescrito.
    case numero(Double)
    case texto(String)
    case lista([ValorJSON])
    case objeto([String: ValorJSON])

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .nulo }
        else if let b = try? c.decode(Bool.self) { self = .booleano(b) }
        else if let n = try? c.decode(Double.self) { self = .numero(n) }
        else if let t = try? c.decode(String.self) { self = .texto(t) }
        else if let l = try? c.decode([ValorJSON].self) { self = .lista(l) }
        else { self = .objeto(try c.decode([String: ValorJSON].self)) }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .nulo: try c.encodeNil()
        case .booleano(let b): try c.encode(b)
        case .numero(let n): try c.encode(n)
        case .texto(let t): try c.encode(t)
        case .lista(let l): try c.encode(l)
        case .objeto(let o): try c.encode(o)
        }
    }
}
