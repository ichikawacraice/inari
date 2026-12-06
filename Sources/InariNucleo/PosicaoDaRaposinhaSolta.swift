import CoreGraphics

/// Canto de baixo à esquerda da janela da raposinha solta, em coordenadas globais do AppKit (INA-F80).
public struct PontoNaTela: Codable, Sendable, Equatable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

/// Onde a janela da raposinha solta nasce: na posição guardada, se ela inteira cabe numa tela; senão no canto.
public enum PosicaoDaRaposinhaSolta {
    /// Distância do canto inferior direito da área visível da tela principal.
    public static let margem: CGFloat = 40

    /// `telas` e `principal` são áreas visíveis (`visibleFrame`).
    public static func origem(guardada: PontoNaTela?, tamanho: CGSize, telas: [CGRect], principal: CGRect?) -> CGPoint {
        if let guardada {
            let quadro = CGRect(origin: CGPoint(x: guardada.x, y: guardada.y), size: tamanho)
            if telas.contains(where: { $0.contains(quadro) }) { return quadro.origin }
        }
        guard let tela = principal ?? telas.first else { return .zero }
        return CGPoint(x: tela.maxX - tamanho.width - margem, y: tela.minY + margem)
    }
}
