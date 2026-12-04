import CoreGraphics
import Foundation
import ImageIO
import InariNucleo
import Testing

@Suite struct AnimacaoWebPTests {
    private static let pasta = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/Inari/Recursos/raposinha")

    private static let toleranciaPorCanal = 2

    private func bytes(_ imagem: CGImage) -> [UInt8] {
        let (w, h) = (imagem.width, imagem.height)
        var b = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = CGContext(
            data: &b, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        ctx.draw(imagem, in: CGRect(x: 0, y: 0, width: w, height: h))
        return b
    }

    @Test(arguments: ["10-levantar-e-alongar.webp", "02-comemoracao.webp"])
    func quadrosIguaisAoImageIO(_ nome: String) throws {
        let url = Self.pasta.appendingPathComponent(nome)
        let animacao = try #require(AnimacaoWebP(url: url))
        let fonte = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
        #expect(animacao.quantidade == 200)
        let conferidos: Set = [0, 57, 120, 199]
        for i in 0..<animacao.quantidade {
            let quadro = try #require(animacao.proximo(), "quadro \(i)")
            #expect(abs(quadro.duracao - 0.05) < 0.0001)
            guard conferidos.contains(i) else { continue }
            let esperado = bytes(try #require(CGImageSourceCreateImageAtIndex(fonte, i, nil)))
            let obtido = bytes(quadro.imagem)
            #expect(obtido.count == esperado.count)
            let maior = zip(obtido, esperado).map { abs(Int($0) - Int($1)) }.max() ?? 0
            #expect(maior <= Self.toleranciaPorCanal, "quadro \(i) difere em \(maior)")
        }
        #expect(animacao.proximo() == nil)
    }

    @Test func pngEhUmQuadroSo() throws {
        let animacao = try #require(AnimacaoWebP(url: Self.pasta.appendingPathComponent("00-repouso.png")))
        #expect(animacao.quantidade == 1)
        #expect(animacao.proximo() != nil)
        #expect(animacao.proximo() == nil)
    }
}
