import CoreGraphics
import Foundation
import ImageIO

/// Toca um WebP animado em ordem, compondo cada quadro sobre o anterior numa única tela.
///
/// O ImageIO recompõe a animação desde o quadro 0 a cada `CGImageSourceCreateImageAtIndex`,
/// e os quadros destes WebP são retalhos desenhados sobre o anterior: o quadro 199 custava
/// ~120 ms. Aqui cada quadro (`ANMF`) vira um WebP solto, decodificado em ~1,5 ms, e é
/// composto na tela que já tem o anterior. Memória: uma tela, nunca a animação inteira.
/// Arquivo que não é WebP animado (PNG, WebP parado) vira um quadro só.
public final class AnimacaoWebP {
    private static let duracaoPadrao: TimeInterval = 0.1

    private struct Quadro {
        let retangulo: CGRect  // já no sistema do CGContext (origem embaixo)
        let duracao: TimeInterval
        let descartar: Bool
        let misturar: Bool
        let dados: Data  // WebP solto com só este quadro
    }

    private let quadros: [Quadro]
    private let parada: CGImage?
    private let tela: CGContext?
    private var indice = 0
    private var descartarAntes: CGRect?

    public init?(url: URL) {
        guard let dados = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
        if let (largura, altura, quadros) = Self.lerAnimacao(dados), !quadros.isEmpty,
           let tela = CGContext(
               data: nil, width: largura, height: altura, bitsPerComponent: 8, bytesPerRow: 0,
               space: CGColorSpace(name: CGColorSpace.sRGB)!,
               bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
           )
        {
            tela.interpolationQuality = .none
            self.quadros = quadros
            self.tela = tela
            self.parada = nil
            return
        }
        guard let fonte = CGImageSourceCreateWithData(dados as CFData, nil),
              let imagem = CGImageSourceCreateImageAtIndex(fonte, 0, nil)
        else { return nil }
        self.quadros = []
        self.tela = nil
        self.parada = imagem
    }

    public var quantidade: Int { parada == nil ? quadros.count : 1 }

    /// O próximo quadro já composto, ou nil quando a animação acabou.
    public func proximo() -> (imagem: CGImage, duracao: TimeInterval)? {
        defer { indice += 1 }
        if let parada { return indice == 0 ? (parada, Self.duracaoPadrao) : nil }
        guard indice < quadros.count, let tela else { return nil }
        let quadro = quadros[indice]
        if let r = descartarAntes { tela.clear(r) }
        if !quadro.misturar { tela.clear(quadro.retangulo) }
        if let fonte = CGImageSourceCreateWithData(quadro.dados as CFData, nil),
           let imagem = CGImageSourceCreateImageAtIndex(fonte, 0, nil)
        {
            tela.draw(imagem, in: quadro.retangulo)
        }
        descartarAntes = quadro.descartar ? quadro.retangulo : nil
        guard let composta = tela.makeImage() else { return nil }
        return (composta, quadro.duracao)
    }

    // MARK: - Contêiner RIFF/WebP

    private static func lerAnimacao(_ d: Data) -> (Int, Int, [Quadro])? {
        let o = d.startIndex
        guard d.count >= 12, texto(d, o) == "RIFF", texto(d, o + 8) == "WEBP" else { return nil }
        var largura = 0, altura = 0
        var quadros: [Quadro] = []
        for (tipo, corpo) in pedacos(d, de: o + 12) {
            if tipo == "VP8X", corpo.count >= 10 {
                largura = numero24(corpo, 4) + 1
                altura = numero24(corpo, 7) + 1
            } else if tipo == "ANMF", corpo.count > 16, altura > 0 {
                let x = numero24(corpo, 0) * 2, y = numero24(corpo, 3) * 2
                let w = numero24(corpo, 6) + 1, h = numero24(corpo, 9) + 1
                let ms = numero24(corpo, 12)
                let bandeiras = corpo[corpo.startIndex + 15]
                guard let solto = webpSolto(corpo.dropFirst(16), largura: w, altura: h) else { continue }
                quadros.append(Quadro(
                    retangulo: CGRect(x: x, y: altura - y - h, width: w, height: h),
                    duracao: ms > 0 ? Double(ms) / 1000 : duracaoPadrao,
                    descartar: bandeiras & 0x01 != 0,
                    misturar: bandeiras & 0x02 == 0,
                    dados: solto
                ))
            }
        }
        return largura > 0 ? (largura, altura, quadros) : nil
    }

    /// Monta um WebP de um quadro só com os sub-pedaços do `ANMF` (ALPH? + VP8, ou VP8L).
    private static func webpSolto(_ sub: Data, largura: Int, altura: Int) -> Data? {
        let partes = pedacos(sub, de: sub.startIndex)
        guard partes.contains(where: { $0.tipo == "VP8 " || $0.tipo == "VP8L" }) else { return nil }
        var corpo = Data()
        if partes.contains(where: { $0.tipo == "ALPH" }) {
            var vp8x = Data([0x10, 0, 0, 0])  // bandeira de alfa
            vp8x.append(contentsOf: bytes24(largura - 1) + bytes24(altura - 1))
            corpo.append(pedaco("VP8X", vp8x))
        }
        for p in partes { corpo.append(pedaco(p.tipo, p.corpo)) }
        var arquivo = Data("RIFF".utf8)
        arquivo.append(contentsOf: bytes32(4 + corpo.count))
        arquivo.append(contentsOf: Data("WEBP".utf8))
        arquivo.append(corpo)
        return arquivo
    }

    private static func pedacos(_ d: Data, de inicio: Int) -> [(tipo: String, corpo: Data)] {
        var resultado: [(String, Data)] = []
        var i = inicio
        while i + 8 <= d.endIndex {
            let tamanho = Int(d[i + 4]) | Int(d[i + 5]) << 8 | Int(d[i + 6]) << 16 | Int(d[i + 7]) << 24
            let fim = i + 8 + tamanho
            guard tamanho >= 0, fim <= d.endIndex else { break }
            resultado.append((texto(d, i), d[(i + 8)..<fim]))
            i = fim + (tamanho & 1)
        }
        return resultado
    }

    private static func pedaco(_ tipo: String, _ corpo: Data) -> Data {
        var p = Data(tipo.utf8)
        p.append(contentsOf: bytes32(corpo.count))
        p.append(corpo)
        if corpo.count & 1 == 1 { p.append(0) }
        return p
    }

    /// `i` é índice absoluto (fatias de `Data` guardam os índices do original).
    private static func texto(_ d: Data, _ i: Int) -> String {
        String(decoding: d[i..<(i + 4)], as: UTF8.self)
    }

    private static func numero24(_ d: Data, _ deslocamento: Int) -> Int {
        let i = d.startIndex + deslocamento
        return Int(d[i]) | Int(d[i + 1]) << 8 | Int(d[i + 2]) << 16
    }

    private static func bytes24(_ n: Int) -> [UInt8] { [UInt8(n & 0xFF), UInt8(n >> 8 & 0xFF), UInt8(n >> 16 & 0xFF)] }
    private static func bytes32(_ n: Int) -> [UInt8] { bytes24(n) + [UInt8(n >> 24 & 0xFF)] }
}

extension AnimacaoWebP: FonteDeQuadros {}
