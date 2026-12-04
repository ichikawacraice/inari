import CoreGraphics
import Foundation

/// Onde estão os olhos e o nariz da raposinha num quadro, em fração do quadro (0…1, origem em cima à esquerda).
public struct MedidaDaCabeca: Equatable, Sendable {
    /// Olhos: esq (menor x) e dir; nil se não mediu o par.
    public let olhoEsq: CGPoint?
    public let olhoDir: CGPoint?
    public let nariz: CGPoint?
    /// Média das duas manchas, em fração da área do quadro; 0 sem par.
    public let areaDoOlho: Double

    public init(olhoEsq: CGPoint?, olhoDir: CGPoint?, nariz: CGPoint?, areaDoOlho: Double) {
        self.olhoEsq = olhoEsq
        self.olhoDir = olhoDir
        self.nariz = nariz
        self.areaDoOlho = areaDoOlho
    }
}

/// Transformação que leva a cabeça da referência até a cabeça do quadro medido.
public struct AncoraDaCabeca: Equatable, Sendable {
    /// Translação em fração do quadro (y para baixo).
    public let dx: Double
    public let dy: Double
    /// 1 = igual à referência.
    public let escala: Double
    /// Radianos, sentido horário na imagem (y para baixo).
    public let giro: Double
    /// Ponto médio dos olhos da referência, em fração (pivô de giro e escala).
    public let centro: CGPoint

    public init(dx: Double, dy: Double, escala: Double, giro: Double, centro: CGPoint) {
        self.dx = dx
        self.dy = dy
        self.escala = escala
        self.giro = giro
        self.centro = centro
    }

    public static let neutra = AncoraDaCabeca(dx: 0, dy: 0, escala: 1, giro: 0, centro: CGPoint(x: 0.5, y: 0.56))
}

public enum MedidorDaCabeca {
    public static let lado = 128
    /// Escala mínima do par de olhos para valer como âncora (a ¾ esquerda chega a ~0,76).
    static let escalaMinima = 0.75
    /// Quanto o nariz pode se afastar da translação anterior; além disso é olho fechado ou boca, não nariz.
    static let saltoMaximoDoNariz = 0.03

    private struct Mancha {
        var area: Int
        var centro: CGPoint  // em fração
    }

    /// RGBA8 premultiplicado, linha 0 = topo.
    public static func medir(rgba: [UInt8], lado: Int) -> MedidaDaCabeca {
        let total = lado * lado
        guard lado > 0, rgba.count >= total * 4 else {
            return MedidaDaCabeca(olhoEsq: nil, olhoDir: nil, nariz: nil, areaDoOlho: 0)
        }
        var escuro = [Bool](repeating: false, count: total)
        for i in 0..<total {
            let a = Int(rgba[i * 4 + 3])
            guard a >= 200 else { continue }
            // Desfaz o premultiplicado para comparar a cor de verdade.
            let r = Int(rgba[i * 4]) * 255 / a
            let g = Int(rgba[i * 4 + 1]) * 255 / a
            let b = Int(rgba[i * 4 + 2]) * 255 / a
            escuro[i] = (3 * r + 6 * g + b) < 700
        }

        var manchas: [Mancha] = []
        var visto = [Bool](repeating: false, count: total)
        var pilha: [Int] = []
        for inicio in 0..<total where escuro[inicio] && !visto[inicio] {
            visto[inicio] = true
            pilha.append(inicio)
            var area = 0
            var somaX = 0
            var somaY = 0
            while let p = pilha.popLast() {
                let x = p % lado
                let y = p / lado
                area += 1
                somaX += x
                somaY += y
                if x > 0, escuro[p - 1], !visto[p - 1] { visto[p - 1] = true; pilha.append(p - 1) }
                if x < lado - 1, escuro[p + 1], !visto[p + 1] { visto[p + 1] = true; pilha.append(p + 1) }
                if y > 0, escuro[p - lado], !visto[p - lado] { visto[p - lado] = true; pilha.append(p - lado) }
                if y < lado - 1, escuro[p + lado], !visto[p + lado] { visto[p + lado] = true; pilha.append(p + lado) }
            }
            let l = Double(lado)
            manchas.append(
                Mancha(
                    area: area,
                    centro: CGPoint(
                        x: (Double(somaX) / Double(area) + 0.5) / l, y: (Double(somaY) / Double(area) + 0.5) / l)))
        }

        let areaDoQuadro = Double(total)
        let minOlho = 0.0025 * areaDoQuadro
        let minNariz = 0.0006 * areaDoQuadro

        // Par de olhos: as duas maiores manchas grandes que formem um par plausível.
        let grandes = manchas.filter { Double($0.area) >= minOlho }.sorted { $0.area > $1.area }
        var par: (Mancha, Mancha)?
        busca: for i in 0..<grandes.count {
            for j in (i + 1)..<max(grandes.count, i + 1) {
                let esq = grandes[i].centro.x <= grandes[j].centro.x ? grandes[i] : grandes[j]
                let dir = grandes[i].centro.x <= grandes[j].centro.x ? grandes[j] : grandes[i]
                let dx = abs(dir.centro.x - esq.centro.x)
                let dy = abs(dir.centro.y - esq.centro.y)
                if dx >= 0.15, dx <= 0.40, dy <= 0.35 * dx {
                    par = (esq, dir)
                    break busca
                }
            }
        }

        // Nariz: mancha pequena mais próxima do ponto esperado.
        let candidatas = manchas.filter { Double($0.area) >= minNariz && Double($0.area) < minOlho }
        let alvo: CGPoint
        if let par {
            let meio = CGPoint(
                x: (par.0.centro.x + par.1.centro.x) / 2, y: (par.0.centro.y + par.1.centro.y) / 2)
            let d = hypot(par.1.centro.x - par.0.centro.x, par.1.centro.y - par.0.centro.y)
            alvo = CGPoint(x: meio.x, y: meio.y + 0.35 * d)
        } else {
            alvo = CGPoint(x: 0.54, y: 0.62)
        }
        let nariz = candidatas.min {
            hypot($0.centro.x - alvo.x, $0.centro.y - alvo.y) < hypot($1.centro.x - alvo.x, $1.centro.y - alvo.y)
        }?.centro

        return MedidaDaCabeca(
            olhoEsq: par?.0.centro, olhoDir: par?.1.centro, nariz: nariz,
            areaDoOlho: par.map { Double($0.0.area + $0.1.area) / 2 / areaDoQuadro } ?? 0)
    }

    /// Desenha em 128² sRGB e mede.
    public static func medir(_ imagem: CGImage) -> MedidaDaCabeca {
        let l = lado
        var buf = [UInt8](repeating: 0, count: l * l * 4)
        let desenhou: Bool = buf.withUnsafeMutableBytes { bytes in
            guard let espaco = CGColorSpace(name: CGColorSpace.sRGB),
                let ctx = CGContext(
                    data: bytes.baseAddress, width: l, height: l, bitsPerComponent: 8, bytesPerRow: l * 4,
                    space: espaco, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            ctx.interpolationQuality = .medium
            ctx.draw(imagem, in: CGRect(x: 0, y: 0, width: l, height: l))
            return true
        }
        guard desenhou else { return MedidaDaCabeca(olhoEsq: nil, olhoDir: nil, nariz: nil, areaDoOlho: 0) }
        return medir(rgba: buf, lado: l)
    }

    public static func ancora(
        _ m: MedidaDaCabeca, referencia r: MedidaDaCabeca, anterior: AncoraDaCabeca?
    ) -> AncoraDaCabeca? {
        guard let rE = r.olhoEsq, let rD = r.olhoDir else { return nil }
        let meioRef = CGPoint(x: (rE.x + rD.x) / 2, y: (rE.y + rD.y) / 2)

        if let e = m.olhoEsq, let d = m.olhoDir {
            let escala = hypot(d.x - e.x, d.y - e.y) / hypot(rD.x - rE.x, rD.y - rE.y)
            var giro = atan2(d.y - e.y, d.x - e.x) - atan2(rD.y - rE.y, rD.x - rE.x)
            giro = atan2(sin(giro), cos(giro))
            guard escala >= escalaMinima, escala <= 1.25, abs(giro) <= 25 * Double.pi / 180 else { return nil }
            let meio = CGPoint(x: (e.x + d.x) / 2, y: (e.y + d.y) / 2)
            return AncoraDaCabeca(
                dx: meio.x - meioRef.x, dy: meio.y - meioRef.y, escala: escala, giro: giro, centro: meioRef)
        }

        if let n = m.nariz, let rn = r.nariz {
            let dx = n.x - rn.x
            let dy = n.y - rn.y
            let esperadoX = anterior?.dx ?? 0
            let esperadoY = anterior?.dy ?? 0
            guard hypot(dx - esperadoX, dy - esperadoY) <= saltoMaximoDoNariz else { return anterior }
            return AncoraDaCabeca(
                dx: dx, dy: dy, escala: anterior?.escala ?? 1, giro: anterior?.giro ?? 0,
                centro: meioRef)
        }
        return nil
    }
}
