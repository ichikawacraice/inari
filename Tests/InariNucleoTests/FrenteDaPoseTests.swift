import CoreGraphics
import Foundation
import ImageIO
import InariNucleo
import Testing

/// Patas e objetos da pose voltam por cima do acessório (INA-F75), com a arte real do kit.
@Suite struct FrenteDaPoseTests {
    private static let kit = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/Inari/Recursos/raposinha/kit")

    private static func imagem(_ nome: String) throws -> CGImage {
        let url = kit.appendingPathComponent(nome)
        let fonte = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
        return try #require(CGImageSourceCreateImageAtIndex(fonte, 0, nil))
    }

    /// Alfa do pixel (x, y), y a partir do topo.
    private static func alfa(_ imagem: CGImage, _ x: Int, _ y: Int) -> UInt8 {
        let l = imagem.width
        var buf = [UInt8](repeating: 0, count: l * l * 4)
        buf.withUnsafeMutableBytes { bytes in
            let ctx = CGContext(
                data: bytes.baseAddress, width: l, height: l, bitsPerComponent: 8, bytesPerRow: l * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            ctx?.draw(imagem, in: CGRect(x: 0, y: 0, width: l, height: l))
        }
        return buf[(y * l + x) * 4 + 3]
    }

    private static func frente(_ arquivo: String) throws -> CGImage? {
        let modelo = try imagem("modelo/olhar-centro.png")
        let quadro = try imagem(arquivo)
        let ancora = try #require(
            MedidorDaCabeca.ancora(
                MedidorDaCabeca.medir(quadro), referencia: MedidorDaCabeca.medir(modelo), anterior: nil))
        return FrenteDaPose.frente(quadro, modelo: modelo, ancora: ancora)
    }

    @Test func digitandoPoeOTecladoEAsPatasNaFrenteENaoOsOlhos() throws {
        let frente = try #require(try Self.frente("digitando/04.png"))
        #expect(Self.alfa(frente, 175, 242) > 200)  // teclado
        #expect(Self.alfa(frente, 120, 228) > 200)  // pata esquerda
        #expect(Self.alfa(frente, 127, 182) == 0)  // olho
        #expect(Self.alfa(frente, 85, 240) == 0)  // bochecha ao lado da pata: o cachecol aparece
    }

    /// Reserva com arte de outra versão (360 px, fora do kit): não se compara com o modelo, que daria falso positivo.
    @Test func arteForaDoKitNaoTemFrente() throws {
        let modelo = try Self.imagem("modelo/olhar-centro.png")
        let antiga = try Self.imagem("../04-triste.png")
        #expect(FrenteDaPose.frente(antiga, modelo: modelo, ancora: .neutra) == nil)
    }

    @Test func oModeloNaoTemNadaNaFrente() throws {
        #expect(try Self.frente("modelo/olhar-centro.png") == nil)
    }
}
