import CoreGraphics
import Foundation
import ImageIO
import Testing

@testable import InariNucleo

private let lado = 128
private let laranja: [UInt8] = [247, 116, 42, 255]
private let escuro: [UInt8] = [38, 19, 9, 255]

private func quadro(fundo: [UInt8] = laranja) -> [UInt8] {
    var b = [UInt8](repeating: 0, count: lado * lado * 4)
    for i in 0..<(lado * lado) { for c in 0..<4 { b[i * 4 + c] = fundo[c] } }
    return b
}

private func disco(_ b: inout [UInt8], _ cx: Double, _ cy: Double, raio: Double) {
    for y in 0..<lado {
        for x in 0..<lado {
            let dx = Double(x) + 0.5 - cx
            let dy = Double(y) + 0.5 - cy
            if dx * dx + dy * dy <= raio * raio {
                for c in 0..<4 { b[(y * lado + x) * 4 + c] = escuro[c] }
            }
        }
    }
}

private func traco(_ b: inout [UInt8], _ cx: Double, _ cy: Double) {
    let x0 = Int((cx - 5).rounded()), y0 = Int(cy.rounded())
    for x in x0..<(x0 + 10) { for c in 0..<4 { b[(y0 * lado + x) * 4 + c] = escuro[c] } }
}

private func cena(dy: Double = 0, afastamento: Double = 1, giro: Double = 0, narizDy: Double? = nil) -> [UInt8] {
    var b = quadro()
    let meio = (x: 66.5, y: 72.0)
    for olho in [(50.0, 74.0), (83.0, 70.0)] {
        var ox = (olho.0 - meio.x) * afastamento
        var oy = (olho.1 - meio.y) * afastamento
        let c = cos(giro), s = sin(giro)
        (ox, oy) = (ox * c - oy * s, ox * s + oy * c)
        disco(&b, meio.x + ox, meio.y + oy + dy, raio: 6)
    }
    disco(&b, 69, 79 + (narizDy ?? dy), raio: 2.5)
    return b
}

private func perto(_ p: CGPoint?, _ x: Double, _ y: Double, _ tol: Double = 0.01) -> Bool {
    guard let p else { return false }
    return abs(p.x - x / Double(lado)) <= tol && abs(p.y - y / Double(lado)) <= tol
}

@Suite("AncoraDaCabeca")
struct AncoraDaCabecaTests {
    @Test func paresDeOlhosMedem() {
        let m = MedidorDaCabeca.medir(rgba: cena(), lado: lado)
        #expect(perto(m.olhoEsq, 50, 74))
        #expect(perto(m.olhoDir, 83, 70))
        #expect(perto(m.nariz, 69, 79))
        #expect(m.areaDoOlho > 0.0025)
    }

    @Test func mesmoQuadroDaAncoraNeutra() throws {
        let m = MedidorDaCabeca.medir(rgba: cena(), lado: lado)
        let a = try #require(MedidorDaCabeca.ancora(m, referencia: m, anterior: nil))
        #expect(abs(a.dx) < 0.001 && abs(a.dy) < 0.001)
        #expect(abs(a.escala - 1) < 0.001 && abs(a.giro) < 0.001)
    }

    @Test func cabecaQueDesceAcompanha() throws {
        let ref = MedidorDaCabeca.medir(rgba: cena(), lado: lado)
        let m = MedidorDaCabeca.medir(rgba: cena(dy: 14), lado: lado)
        let a = try #require(MedidorDaCabeca.ancora(m, referencia: ref, anterior: nil))
        #expect(abs(a.dy - 14.0 / 128) < 0.01)
        #expect(abs(a.dx) < 0.01)
    }

    @Test func cabecaInclinadaGira() throws {
        let ref = MedidorDaCabeca.medir(rgba: cena(), lado: lado)
        let rad = 10 * Double.pi / 180
        let m = MedidorDaCabeca.medir(rgba: cena(giro: rad), lado: lado)
        let a = try #require(MedidorDaCabeca.ancora(m, referencia: ref, anterior: nil))
        #expect(abs(a.giro - rad) < Double.pi / 180)
        #expect(abs(a.escala - 1) < 0.05)
    }

    @Test func olhoFechadoUsaONariz() throws {
        let ref = MedidorDaCabeca.medir(rgba: cena(), lado: lado)
        var b = quadro()
        traco(&b, 50, 74)
        traco(&b, 83, 70)
        disco(&b, 69, 85, raio: 2.5)
        let m = MedidorDaCabeca.medir(rgba: b, lado: lado)
        #expect(m.olhoEsq == nil && m.olhoDir == nil)
        // Anterior já desceu quase tudo o que o nariz desceu: o nariz é coerente e vale.
        let anterior = AncoraDaCabeca(dx: 0, dy: 0.04, escala: 1.05, giro: 0, centro: AncoraDaCabeca.neutra.centro)
        let a = try #require(MedidorDaCabeca.ancora(m, referencia: ref, anterior: anterior))
        #expect(abs(a.dy - 6.0 / 128) < 0.01)
        #expect(a.escala == 1.05)
    }

    @Test func narizQueSaltaDaAnteriorSegura() throws {
        let ref = MedidorDaCabeca.medir(rgba: cena(), lado: lado)
        var b = quadro()
        traco(&b, 50, 74)
        traco(&b, 83, 70)
        disco(&b, 69, 85, raio: 2.5)
        let m = MedidorDaCabeca.medir(rgba: b, lado: lado)
        let anterior = AncoraDaCabeca(dx: 0, dy: 0, escala: 1.05, giro: 0, centro: AncoraDaCabeca.neutra.centro)
        #expect(MedidorDaCabeca.ancora(m, referencia: ref, anterior: anterior) == anterior)
        #expect(MedidorDaCabeca.ancora(m, referencia: ref, anterior: nil) == nil)
    }

    @Test func semOlhosNemNarizNaoAncora() {
        let ref = MedidorDaCabeca.medir(rgba: cena(), lado: lado)
        let liso = MedidorDaCabeca.medir(rgba: quadro(), lado: lado)
        #expect(MedidorDaCabeca.ancora(liso, referencia: ref, anterior: nil) == nil)
        let vazio = MedidorDaCabeca.medir(rgba: quadro(fundo: [0, 0, 0, 0]), lado: lado)
        #expect(MedidorDaCabeca.ancora(vazio, referencia: ref, anterior: nil) == nil)
    }

    @Test func escalaForaDoLimiteRecusa() {
        let ref = MedidorDaCabeca.medir(rgba: cena(), lado: lado)
        let m = MedidorDaCabeca.medir(rgba: cena(afastamento: 1.4), lado: lado)
        #expect(MedidorDaCabeca.ancora(m, referencia: ref, anterior: nil) == nil)
    }

    @Test func medirCGImageIgualAoBuffer() throws {
        let lado2 = 320
        let k = Double(lado2) / Double(lado)
        let espaco = CGColorSpace(name: CGColorSpace.sRGB)!
        let ctx = try #require(
            CGContext(
                data: nil, width: lado2, height: lado2, bitsPerComponent: 8, bytesPerRow: 0, space: espaco,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.setFillColor(CGColor(colorSpace: espaco, components: [247.0 / 255, 116.0 / 255, 42.0 / 255, 1.0])!)
        ctx.fill(CGRect(x: 0, y: 0, width: lado2, height: lado2))
        ctx.setFillColor(CGColor(colorSpace: espaco, components: [38.0 / 255, 19.0 / 255, 9.0 / 255, 1.0])!)
        for (x, y, r) in [(50.0, 74.0, 6.0), (83.0, 70.0, 6.0), (69.0, 79.0, 2.5)] {
            let cy = Double(lado) - y  // CGContext tem y para cima
            ctx.fillEllipse(in: CGRect(x: (x - r) * k, y: (cy - r) * k, width: 2 * r * k, height: 2 * r * k))
        }
        let imagem = try #require(ctx.makeImage())
        let a = MedidorDaCabeca.medir(imagem)
        let b = MedidorDaCabeca.medir(rgba: cena(), lado: lado)
        for (p, q) in [(a.olhoEsq, b.olhoEsq), (a.olhoDir, b.olhoDir), (a.nariz, b.nariz)] {
            let p = try #require(p), q = try #require(q)
            #expect(abs(p.x - q.x) <= 0.01 && abs(p.y - q.y) <= 0.01)
        }
    }

    // MARK: arte real do app

    private static let pastaDoKit = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/Inari/Recursos/raposinha/kit")

    private func medirArquivo(_ caminho: String) throws -> MedidaDaCabeca {
        let url = Self.pastaDoKit.appendingPathComponent(caminho)
        let fonte = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
        let imagem = try #require(CGImageSourceCreateImageAtIndex(fonte, 0, nil))
        return MedidorDaCabeca.medir(imagem)
    }

    @Test(arguments: [
        ("bocejo", 12), ("espiando", 12), ("bebendo-agua", 12), ("levantando-e-alongando", 12),
        ("comemorando-com-trofeu", 12),
    ])
    func narizSemOlhosNaoSaltaNaArteReal(sequencia: String, quadros: Int) throws {
        let ref = try medirArquivo("modelo/olhar-centro.png")
        var anterior: AncoraDaCabeca?
        for n in 1...quadros {
            let nome = String(format: "%02d", n)
            let m = try medirArquivo("\(sequencia)/\(nome).png")
            let antes = anterior
            anterior = MedidorDaCabeca.ancora(m, referencia: ref, anterior: antes)
            // Sem o par de olhos (olho fechado, boca aberta) a âncora não pode saltar do quadro anterior;
            // com o par, a cabeça pode mesmo ter descido (espiando).
            guard m.olhoEsq == nil || m.olhoDir == nil, let a = anterior else { continue }
            #expect(abs(a.dx - (antes?.dx ?? 0)) < 0.03, "\(sequencia)/\(nome): dx \(a.dx)")
            #expect(abs(a.dy - (antes?.dy ?? 0)) < 0.03, "\(sequencia)/\(nome): dy \(a.dy)")
        }
    }

    @Test func tresQuartosEsquerdaTemAncora() throws {
        let ref = try medirArquivo("modelo/olhar-centro.png")
        let m = try medirArquivo("modelo/vista-tres-quartos-esq.png")
        #expect(MedidorDaCabeca.ancora(m, referencia: ref, anterior: nil) != nil)
    }
}
