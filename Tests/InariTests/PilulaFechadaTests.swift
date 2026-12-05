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

    /// O uso do computador (INA-F73) entra na pílula sem empurrar a cota para fora.
    @Test func usoFicaDentroDaPilula() throws {
        let cota = CotaDaBarra(uso: 62, noLimite: false, texto: "62%", dica: "")
        let carga = CargaDoSistema(cpu: 12, memoria: 18 << 30, memoriaTotal: 36 << 30)
        let largura = larguraFechada(
            comAviso: false, comCota: true, comUso: true, caracteresDoTitulo: 0, notch: 0)
        let pilula = ZStack(alignment: .topLeading) {
            DireitaDaPilula(
                titulo: nil, avisos: 0, cota: cota, uso: carga, largura: largura, notch: 0,
                gatilho: 0, reduzirMovimento: true)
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
        #expect(pixelsLaranja(imagem) > 0, "o anel da cota segue visível com o uso na pílula")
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

    /// O letreiro rola sem parar, também no começo do nome, e emenda uma volta na outra; texto curto não rola.
    @Test func letreiroRolaEmLacoContinuo() {
        let janela = MedidasDoLetreiro.janela
        let volta = Double(300 + LetreiroDeMusica.intervalo) / LetreiroDeMusica.velocidade
        func x(_ t: Double) -> CGFloat { LetreiroDeMusica.deslocamento(em: t, larguraDoTexto: 300, janela: janela) }
        #expect(x(0) == 0)
        #expect(x(0.5) == -15)
        #expect(x(2.5) == -75)
        #expect(abs(x(volta + 0.5) - -15) < 0.001)
        #expect(LetreiroDeMusica.deslocamento(em: 5, larguraDoTexto: 100, janela: janela) == 0)
    }

    /// O letreiro encosta à direita, antes dos ícones (INA-F61): sem ícones, no canto direito, mesmo com
    /// nome curto; nunca por baixo do notch.
    @Test(arguments: [CGFloat(0), 180])
    func letreiroEncostaNaDireita(notch: CGFloat) throws {
        let largura = larguraFechada(
            comAviso: false, comCota: false, comMusica: true, direitaDaMusica: MedidasDoLetreiro.naFaixa,
            caracteresDoTitulo: 0, notch: notch)
        let pilula = DireitaDaPilula(
            titulo: nil, avisos: 0, musica: MusicaNaPilula(texto: "Oi - Eu", capa: nil, soBarrinhas: false),
            cota: nil, largura: largura, notch: notch, gatilho: 0, reduzirMovimento: true)
            .frame(width: largura, height: Self.alturaDaPilula)
            .background(Color.black)

        let renderizador = ImageRenderer(content: pilula)
        renderizador.scale = 1
        let colunas = colunasAcesas(try #require(renderizador.cgImage))
        let ultima = try #require(colunas.last), primeira = try #require(colunas.first)
        // 14 pt de margem à direita, com folga para o desenho da última letra.
        #expect(CGFloat(ultima) >= largura - 14 - 4, "o texto termina em \(ultima) de \(largura)")
        if notch > 0 {
            #expect(CGFloat(primeira) >= largura / 2 + notch / 2, "começa em \(primeira), sob o notch")
        }
    }

    /// Colunas com algum pixel claro sobre o fundo preto.
    private func colunasAcesas(_ imagem: CGImage) -> [Int] {
        let dados = pixels(imagem)
        return (0..<imagem.width).filter { x in
            (0..<imagem.height).contains { y in dados[(y * imagem.width + x) * 4] > 90 }
        }
    }

    private func pixels(_ imagem: CGImage) -> [UInt8] {
        let largura = imagem.width, altura = imagem.height
        var dados = [UInt8](repeating: 0, count: largura * altura * 4)
        let contexto = CGContext(
            data: &dados, width: largura, height: altura, bitsPerComponent: 8, bytesPerRow: largura * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        contexto?.draw(imagem, in: CGRect(x: 0, y: 0, width: largura, height: altura))
        return dados
    }

    /// Conta os pixels perto de `Paleta.laranja` (#F47B20).
    private func pixelsLaranja(_ imagem: CGImage) -> Int {
        let largura = imagem.width, altura = imagem.height
        let dados = pixels(imagem)
        var total = 0
        for i in stride(from: 0, to: dados.count, by: 4)
        where dados[i] > 200 && (90...160).contains(dados[i + 1]) && dados[i + 2] < 80 {
            total += 1
        }
        return total
    }
}
