import CoreGraphics

/// Sombra da ilha aberta e a margem transparente que a janela reserva para ela.
/// As duas moram juntas porque a janela corta tudo o que passa da margem: sombra maior que a margem
/// vira um retângulo de cantos retos em volta da ilha (INA-F45).
enum SombraDaIlha {
    static let opacidade: Double = 0.5
    static let raio: CGFloat = 18
    /// Deslocamento para baixo.
    static let y: CGFloat = 10

    /// Quantos raios a sombra do SwiftUI alcança até sumir (alfa abaixo de 1%), medido pelo
    /// `SombraDaIlhaTests`: o `radius` dela é perto do desvio da gaussiana, não do alcance.
    private static let alcancePorRaio: CGFloat = 2.5

    /// Margem dos lados da forma.
    static let margemLateral: CGFloat = (raio * alcancePorRaio).rounded(.up)
    /// Margem embaixo da forma. Em cima não há: a ilha encosta no topo da tela.
    static let margemInferior: CGFloat = margemLateral + y
}
