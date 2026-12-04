import Foundation

/// Onde o operador quer a ilha. Grava-se como texto (`codigo`).
public enum PreferenciaDeTela: Sendable, Equatable, Hashable, Codable {
    case comNotch
    case nome(String)
    case mouse
    case principal

    private static let prefixoDoNome = "nome:"

    public var codigo: String {
        switch self {
        case .comNotch: "comNotch"
        case .nome(let nome): Self.prefixoDoNome + nome
        case .mouse: "mouse"
        case .principal: "principal"
        }
    }

    /// Código desconhecido vira `.comNotch`.
    public init(codigo: String) {
        switch codigo {
        case "comNotch": self = .comNotch
        case "mouse": self = .mouse
        case "principal": self = .principal
        default:
            if codigo.hasPrefix(Self.prefixoDoNome) {
                self = .nome(String(codigo.dropFirst(Self.prefixoDoNome.count)))
            } else {
                self = .comNotch
            }
        }
    }

    public init(from decoder: Decoder) throws {
        let texto = try decoder.singleValueContainer().decode(String.self)
        self.init(codigo: texto)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(codigo)
    }
}

public struct DescricaoDeTela: Sendable, Equatable {
    public var id: UInt32
    public var nome: String
    public var temNotch: Bool
    public var principal: Bool
    public var temMouse: Bool

    public init(id: UInt32, nome: String, temNotch: Bool, principal: Bool, temMouse: Bool) {
        self.id = id
        self.nome = nome
        self.temNotch = temNotch
        self.principal = principal
        self.temMouse = temMouse
    }
}

/// Id da tela onde a ilha mora. Preferida ausente → a principal; sem principal marcada → a primeira; lista vazia → nil.
public func escolherTela(_ pref: PreferenciaDeTela, entre telas: [DescricaoDeTela]) -> UInt32? {
    let preferida: DescricaoDeTela? = switch pref {
    case .comNotch: telas.first { $0.temNotch }
    case .nome(let nome): telas.first { $0.nome == nome }
    case .mouse: telas.first { $0.temMouse }
    case .principal: telas.first { $0.principal }
    }
    return (preferida ?? telas.first { $0.principal } ?? telas.first)?.id
}
