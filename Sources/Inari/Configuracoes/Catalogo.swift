import SwiftUI

/// Uma seção da janela de configurações.
struct SecaoDeConfiguracao: Identifiable {
    let id: String
    let titulo: String
    /// SF Symbol.
    let icone: String
    let ordem: Int
    let conteudo: @MainActor (ModeloDoApp) -> AnyView
}

enum Catalogo {
    /// Única lista do app: uma linha por seção; quem acrescenta seção põe a linha aqui e o arquivo dela ao lado.
    static let secoes: [SecaoDeConfiguracao] = [.geral, .ilha, .lembretes, .github, .contas].sorted { $0.ordem < $1.ordem }
}
