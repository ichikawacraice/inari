import Foundation

/// O corpo da raposinha em repouso: respira, balança de leve e inclina para o lado do mouse.
///
/// Só números (valores e curvas); quem desenha transforma isto em animações do Core Animation,
/// que rodam no servidor de janelas e não gastam CPU do app a cada quadro.
public enum CorpoVivo {
    public static let cicloDaRespiracao: TimeInterval = 3.6
    public static let amplitudeDaRespiracao: Double = 0.016
    /// Fração do ciclo gasta inspirando; o resto é a expiração, mais lenta.
    public static let fracaoDaInspiracao: Double = 0.4
    /// A largura acompanha metade do que a altura cresce.
    public static let respiracaoNaLargura: Double = 0.5

    /// Balanço: duas oscilações de períodos sem múltiplo comum, somadas (não vira metrônomo).
    /// Amplitudes em graus; juntas dão no máximo `amplitudeDoBalanco`.
    public static let balancos: [(periodo: TimeInterval, graus: Double)] = [(5.3, 0.78), (8.9, 0.42)]
    public static var amplitudeDoBalanco: Double { balancos.reduce(0) { $0 + $1.graus } }

    public static let inclinacaoMaxima: Double = 5
    /// Passo para o lado, em pontos, numa raposinha de `larguraDeReferencia`.
    public static let passoMaximo: Double = 3
    public static let larguraDeReferencia: Double = 80
    /// Mola da atenção: subamortecida, passa um pouco do ponto e volta.
    public static let rigidezDaMola: Double = 60
    public static let amortecimentoDaMola: Double = 9

    /// Distância horizontal do mouse (pt) em que a atenção chega ao máximo.
    private static let alcance: Double = 600
    /// Mais longe que isto, a atenção cai pela metade (o mouse está "em outra coisa").
    private static let longe: Double = 900
    private static let faixaDeQueda: Double = 600

    /// 0…1 ao longo do ciclo (`fase` 0…1): sobe suave na inspiração, desce mais devagar.
    public static func respiracao(fase: Double) -> Double {
        let f = fase - fase.rounded(.down)
        if f < fracaoDaInspiracao { return suave(f / fracaoDaInspiracao) }
        return 1 - suave((f - fracaoDaInspiracao) / (1 - fracaoDaInspiracao))
    }

    /// Escala vertical em `n + 1` pontos igualmente espaçados de um ciclo (o último fecha o laço).
    public static func quadrosDaRespiracao(_ n: Int) -> [Double] {
        (0...n).map { 1 + respiracao(fase: Double($0) / Double(n)) * amplitudeDaRespiracao }
    }

    /// −1…1: para que lado (e quanto) a raposinha presta atenção; nil = sem mouse.
    public static func atencao(mouseDX dx: Double?) -> Double {
        guard let dx else { return 0 }
        let lado = min(max(dx / alcance, -1), 1)
        let queda = suave(min(max((abs(dx) - longe) / faixaDeQueda, 0), 1))
        return lado * (1 - queda / 2)
    }

    private static func suave(_ x: Double) -> Double { x * x * (3 - 2 * x) }
}
