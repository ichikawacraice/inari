import Foundation

/// A que ferramenta a conta pertence.
public enum Produto: String, Sendable, Codable, CaseIterable {
    case claude, codex

    public var nome: String {
        switch self {
        case .claude: "Claude"
        case .codex: "Codex"
        }
    }
}

