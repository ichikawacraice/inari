import CoreGraphics
import Foundation
import ImageIO

struct QuadroWebP {
    let imagem: CGImage
    let duracao: TimeInterval
}

/// Toca quadro a quadro, decodificando só o quadro da vez (memória de 1 quadro, não da animação inteira).
struct AnimacaoWebP {
    private static let duracaoPadrao: TimeInterval = 0.1
    private let fonte: CGImageSource

    init?(url: URL) {
        let opcoes = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let fonte = CGImageSourceCreateWithURL(url as CFURL, opcoes) else { return nil }
        self.fonte = fonte
    }

    var quantidade: Int { CGImageSourceGetCount(fonte) }

    func quadro(_ i: Int) -> QuadroWebP? {
        let opcoes = [kCGImageSourceShouldCache: false] as CFDictionary
        guard i >= 0, i < quantidade,
              let imagem = CGImageSourceCreateImageAtIndex(fonte, i, opcoes)
        else { return nil }
        return QuadroWebP(imagem: imagem, duracao: Self.duracao(fonte, i))
    }

    private static func duracao(_ fonte: CGImageSource, _ indice: Int) -> TimeInterval {
        guard let props = CGImageSourceCopyPropertiesAtIndex(fonte, indice, nil) as? [CFString: Any],
              let webp = props[kCGImagePropertyWebPDictionary] as? [CFString: Any]
        else { return duracaoPadrao }
        let atraso = (webp[kCGImagePropertyWebPDelayTime] as? Double)
            ?? (webp[kCGImagePropertyWebPUnclampedDelayTime] as? Double)
        guard let atraso, atraso > 0 else { return duracaoPadrao }
        return atraso
    }
}
