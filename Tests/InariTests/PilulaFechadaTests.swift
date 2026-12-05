import InariNucleo
import SwiftUI
import Testing
@testable import Inari

/// A pílula fechada desenha o % da cota dentro da parte visível (INA-F26).
@MainActor
struct PilulaFechadaTests {
    private static let larguraDaPilula: CGFloat = 300
    private static let alturaDaPilula: CGFloat = 32
    /// Largura da coluna da ilha aberta, que continua no `ZStack` com a ilha fechada.
    private static let larguraDaIlhaAberta: CGFloat = 730

    @Test func anelDeCotaFicaDentroDaPilula() throws {
        let cota = CotaDaBarra(uso: 62, noLimite: false, texto: "62%", dica: "")
        let pilula = ZStack(alignment: .topLeading) {
            DireitaDaPilula(
                titulo: nil, avisos: 0, cota: cota, largura: Self.larguraDaPilula, notch: 0,
                gatilho: 0, reduzirMovimento: true)
                .frame(height: Self.alturaDaPilula)
            Color.clear.frame(width: Self.larguraDaIlhaAberta, height: 1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .frame(width: Self.larguraDaPilula, height: Self.alturaDaPilula, alignment: .topLeading)
        .clipped()
        .background(Color.black)

        let renderizador = ImageRenderer(content: pilula)
        renderizador.scale = 1
        let imagem = try #require(renderizador.cgImage)
        #expect(pixelsLaranja(imagem) > 0, "o anel e o 62% devem aparecer dentro dos 300 pt da pílula")
    }

    /// Com a música e o resto da faixa direita, nada claro vaza para fora da pílula.
    @Test func musicaFicaDentroDaPilula() throws {
        let cota = CotaDaBarra(uso: 62, noLimite: false, texto: "62%", dica: "")
        let largura = larguraFechada(
            comAviso: true, comCota: true, comMusica: true, direitaDaMusica: MedidasDoLetreiro.naFaixa,
            caracteresDoTitulo: 0, notch: 0)
        let pilula = ZStack(alignment: .topLeading) {
            DireitaDaPilula(
                titulo: nil, avisos: 1,
                musica: MusicaNaPilula(texto: "Uma Faixa Bem Comprida - Banda", capa: nil, soBarrinhas: false),
                cota: cota, largura: largura, notch: 0, gatilho: 0, reduzirMovimento: true)
                .frame(height: Self.alturaDaPilula)
            Color.clear.frame(width: Self.larguraDaIlhaAberta, height: 1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .frame(width: largura, height: Self.alturaDaPilula, alignment: .topLeading)
        .clipped()
        .background(Color.black)

        let renderizador = ImageRenderer(content: pilula)
        renderizador.scale = 1
        let imagem = try #require(renderizador.cgImage)
        #expect(pixelsLaranja(imagem) > 0, "o anel da cota segue visível com o letreiro e o selo")
    }

    /// O letreiro fica parado antes da pausa, rola depois e volta ao começo a cada volta; texto curto não rola.
    @Test func letreiroRolaEmLacoComPausa() {
        let janela: CGFloat = 118
        #expect(LetreiroDeMusica.deslocamento(em: 1, larguraDoTexto: 300, janela: janela) == 0)
        #expect(LetreiroDeMusica.deslocamento(em: 2.5, larguraDoTexto: 300, janela: janela) == -30)
        let volta = LetreiroDeMusica.pausa + Double(300 + LetreiroDeMusica.intervalo) / LetreiroDeMusica.velocidade
        #expect(LetreiroDeMusica.deslocamento(em: volta + 0.5, larguraDoTexto: 300, janela: janela) == 0)
        #expect(LetreiroDeMusica.deslocamento(em: 5, larguraDoTexto: 100, janela: janela) == 0)
    }

    /// Conta os pixels perto de `Paleta.laranja` (#F47B20).
    private func pixelsLaranja(_ imagem: CGImage) -> Int {
        let largura = imagem.width, altura = imagem.height
        var dados = [UInt8](repeating: 0, count: largura * altura * 4)
        let contexto = CGContext(
            data: &dados, width: largura, height: altura, bitsPerComponent: 8, bytesPerRow: largura * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        contexto?.draw(imagem, in: CGRect(x: 0, y: 0, width: largura, height: altura))
        var total = 0
        for i in stride(from: 0, to: dados.count, by: 4)
        where dados[i] > 200 && (90...160).contains(dados[i + 1]) && dados[i + 2] < 80 {
            total += 1
        }
        return total
    }
}
