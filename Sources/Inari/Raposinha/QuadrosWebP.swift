import CoreGraphics
import Foundation
import ImageIO

struct QuadroWebP {
    let imagem: CGImage
    let duracao: TimeInterval
}

enum QuadrosWebP {
    private static let duracaoPadrao: TimeInterval = 0.1

    static func carregar(_ url: URL) -> [QuadroWebP] {
        guard let fonte = CGImageSourceCreateWithURL(url as CFURL, nil) else { return [] }
        return (0..<CGImageSourceGetCount(fonte)).compactMap { i in
            guard let imagem = CGImageSourceCreateImageAtIndex(fonte, i, nil) else { return nil }
            return QuadroWebP(imagem: imagem, duracao: duracao(fonte, i))
        }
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
