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

    @Test(arguments: ["10-levantar-e-alongar.webp", "02-comemoracao.webp", "05-falando.webp"])
    func quadrosIguaisAoImageIO(_ nome: String) throws {
        let url = Self.pasta.appendingPathComponent(nome)
        let animacao = try #require(AnimacaoWebP(url: url))
        let fonte = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
        #expect(animacao.quantidade == CGImageSourceGetCount(fonte))
        #expect(animacao.quantidade > 1)
        let ultimo = animacao.quantidade - 1
        let conferidos: Set = [0, ultimo / 3, 2 * ultimo / 3, ultimo]
        var total: TimeInterval = 0
        for i in 0..<animacao.quantidade {
            let quadro = try #require(animacao.proximo(), "quadro \(i)")
            total += quadro.duracao
            guard conferidos.contains(i) else { continue }
            let esperado = bytes(try #require(CGImageSourceCreateImageAtIndex(fonte, i, nil)))
            let obtido = bytes(quadro.imagem)
            #expect(obtido.count == esperado.count)
            let maior = zip(obtido, esperado).map { abs(Int($0) - Int($1)) }.max() ?? 0
            #expect(maior <= Self.toleranciaPorCanal, "quadro \(i) difere em \(maior)")
        }
        #expect(abs(total - 10) < 0.001)
        #expect(animacao.proximo() == nil)
    }

    @Test func pngEhUmQuadroSo() throws {
        let animacao = try #require(AnimacaoWebP(url: Self.pasta.appendingPathComponent("00-repouso.png")))
        #expect(animacao.quantidade == 1)
        #expect(animacao.proximo() != nil)
        #expect(animacao.proximo() == nil)
    }

    @Test func kitV13() throws {
        for (nome, total) in [("v13-piscada.webp", 0.35), ("v13-fala.webp", 0.6)] {
            let animacao = try #require(AnimacaoWebP(url: Self.pasta.appendingPathComponent(nome)))
            #expect(animacao.quantidade == 5, "\(nome)")
            var soma: TimeInterval = 0
            while let q = animacao.proximo() { soma += q.duracao }
            #expect(abs(soma - total) < 0.001, "\(nome): \(soma)")
        }
        let repouso = try #require(AnimacaoWebP(url: Self.pasta.appendingPathComponent("v13-repouso.png")))
        #expect(repouso.quantidade == 1)
    }
}
