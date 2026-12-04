import CoreGraphics
import Observation

enum Aba: Hashable { case precisaDeVoce, contas, ajustes }

/// Ponte entre a janela (`JanelaDaIlha`) e a vista (`IlhaView`).
@MainActor @Observable
final class EstadoDaIlha {
    var aberta = false
    var abertaSozinha = false
    var aba: Aba = .precisaDeVoce
    /// Altura natural do conteúdo, medida pela `IlhaView`.
    var alturaDoConteudo: CGFloat = 0
    /// Altura da pílula na tela atual (cobre o notch); a janela atualiza.
    var alturaFechada: CGFloat = 32
}
