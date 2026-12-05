import CoreGraphics

/// Junta as peças do look numa imagem só, na ordem dada (de baixo para cima), do tamanho da primeira (INA-F44).
/// As peças do kit vêm alinhadas ao quadro inteiro: basta desenhar uma sobre a outra.
enum CompositorDeLook {
    static func compor(_ camadas: [CGImage]) -> CGImage? {
        guard let primeira = camadas.first else { return nil }
        if camadas.count == 1 { return primeira }
        let largura = primeira.width
        let altura = primeira.height
        guard
            let contexto = CGContext(
                data: nil, width: largura, height: altura, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        let quadro = CGRect(x: 0, y: 0, width: largura, height: altura)
        for camada in camadas { contexto.draw(camada, in: quadro) }
        return contexto.makeImage()
    }
}
