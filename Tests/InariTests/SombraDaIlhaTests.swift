import SwiftUI
import Testing
@testable import Inari

/// A sombra da ilha aberta cabe inteira na margem da janela; senão a borda da janela a corta
/// num retângulo de cantos retos (INA-F45).
@MainActor
struct SombraDaIlhaTests {
    private static let larguraDaForma: CGFloat = 400
    private static let alturaDaForma: CGFloat = 200
    /// Alfa máximo tolerado na borda da janela (de 255): abaixo de 1% não se vê.
    private static let alfaMaximoNaBorda: UInt8 = 2

    @Test func sombraSomeAntesDaBordaDaJanela() throws {
        let raio: CGFloat = 28
        let forma = UnevenRoundedRectangle(bottomLeadingRadius: raio, bottomTrailingRadius: raio)
        let janela = forma
            .fill(Color.black)
            .shadow(
                color: .black.opacity(SombraDaIlha.opacidade), radius: SombraDaIlha.raio, x: 0,
                y: SombraDaIlha.y)
            .frame(width: Self.larguraDaForma, height: Self.alturaDaForma)
            .frame(
                width: Self.larguraDaForma + 2 * SombraDaIlha.margemLateral,
                height: Self.alturaDaForma + SombraDaIlha.margemInferior, alignment: .top)

        let renderizador = ImageRenderer(content: janela)
        renderizador.scale = 1
        let imagem = try #require(renderizador.cgImage)
        let alfas = Alfas(imagem)

        let bordaEsquerda = (0..<alfas.altura).map { alfas[0, $0] }.max() ?? 0
        let bordaDireita = (0..<alfas.altura).map { alfas[alfas.largura - 1, $0] }.max() ?? 0
        let bordaDeBaixo = (0..<alfas.largura).map { alfas[$0, alfas.altura - 1] }.max() ?? 0
        #expect(bordaEsquerda <= Self.alfaMaximoNaBorda, "sombra cortada na borda esquerda")
        #expect(bordaDireita <= Self.alfaMaximoNaBorda, "sombra cortada na borda direita")
        #expect(bordaDeBaixo <= Self.alfaMaximoNaBorda, "sombra cortada na borda de baixo")
        #expect(alfas[alfas.largura / 2, Int(Self.alturaDaForma) + 4] > 20, "a sombra ainda existe embaixo")
    }
}

/// Canal alfa de uma imagem, com (0, 0) no canto de cima à esquerda.
private struct Alfas {
    let largura: Int
    let altura: Int
    private let dados: [UInt8]

    init(_ imagem: CGImage) {
        largura = imagem.width
        altura = imagem.height
        var dados = [UInt8](repeating: 0, count: largura * altura * 4)
        let contexto = CGContext(
            data: &dados, width: largura, height: altura, bitsPerComponent: 8, bytesPerRow: largura * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        contexto?.draw(imagem, in: CGRect(x: 0, y: 0, width: largura, height: altura))
        self.dados = dados
    }

    subscript(x: Int, y: Int) -> UInt8 { dados[(y * largura + x) * 4 + 3] }
}
