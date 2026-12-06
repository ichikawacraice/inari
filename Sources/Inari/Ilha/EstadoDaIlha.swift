import CoreGraphics
import Observation

enum Aba: Hashable { case precisaDeVoce, perguntas, sessoes, uso, musica, contas, agenda, lojinha, ajustes }

/// Ponte entre a janela (`JanelaDaIlha`) e a vista (`IlhaView`).
@MainActor @Observable
final class EstadoDaIlha {
    var aberta = false
    var abertaSozinha = false
    var aba: Aba = .precisaDeVoce
    /// "Mostrar" do véu do modo reunião: revela os avisos até a ilha fechar.
    var revelarNaReuniao = false
    /// Altura natural do conteúdo, medida pela `IlhaView`.
    var alturaDoConteudo: CGFloat = 0
    /// Altura do conteúdo que a forma desenha. A janela copia `alturaDoConteudo` para cá só depois de
    /// crescer: se a janela crescesse no meio da animação da altura, a forma descia e voltava (INA-F33).
    var alturaDaForma: CGFloat = 0
    /// Altura da pílula na tela atual (cobre o notch); a janela atualiza.
    var alturaFechada: CGFloat = 32
}
