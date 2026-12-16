import SwiftUI

/// Uma seção da janela de configurações.
struct SecaoDeConfiguracao: Identifiable {
    let id: String
    /// Computado: a lista lateral muda na troca de idioma.
    var titulo: String { tituloNoIdioma() }
    private let tituloNoIdioma: @Sendable () -> String
    /// SF Symbol.
    let icone: String
    let ordem: Int
    let conteudo: @MainActor (ModeloDoApp) -> AnyView

    init(
        id: String, titulo: @autoclosure @escaping @Sendable () -> String, icone: String, ordem: Int,
        conteudo: @escaping @MainActor (ModeloDoApp) -> AnyView
    ) {
        self.id = id
        self.tituloNoIdioma = titulo
        self.icone = icone
        self.ordem = ordem
        self.conteudo = conteudo
    }
}

enum Catalogo {
    /// Única lista do app: uma linha por seção; quem acrescenta seção põe a linha aqui e o arquivo dela ao lado.
    static let secoes: [SecaoDeConfiguracao] = [.geral, .conexoes, .ilha, .lembretes, .reunioes, .contas, .apoie, .sobre].sorted { $0.ordem < $1.ordem }
}
