import CoreGraphics
import Foundation

/// O que a pose traz à frente do pescoço — patas levantadas, teclado, coração, troféu — recortado do quadro para
/// ser desenhado de novo por cima do acessório (INA-F75).
///
/// O acessório é desenhado sobre o modelo (`olhar-centro`), que tem as patas apoiadas na borda; por isso a frente
/// não é "as patas", e sim o que o quadro tem de diferente do modelo alinhado pela âncora, abaixo da boca. A borda do
/// contorno do modelo fica de fora (a âncora erra uns pixels quando a cabeça se mexe) e manchas finas somem na limpeza.
public enum FrenteDaPose {
    /// Soma de |ΔR| + |ΔG| + |ΔB| (0…765) para o pixel contar como diferente do modelo.
    static let diferencaMinima = 60
    /// Alfa mínimo para o pixel contar como presente (0…255).
    static let alfaPresente: UInt8 = 128
    /// Linha da boca do modelo, em fração do quadro (y para baixo): só abaixo dela há o que vá à frente do pescoço.
    static let linhaDaBoca = 0.64
    /// Meia largura, em fração do quadro, da faixa em volta do contorno do modelo que não conta como diferença.
    static let bordaDoContorno = 5.0 / 320
    /// Raio da limpeza (abertura), em fração do quadro: some com diferença mais fina que isto.
    static let raioDaLimpeza = 2.0 / 320
    /// Folga, em fração do quadro, de cada lado do trecho de uma linha: a pata parada sobre a pata do modelo não
    /// difere dele e entra por aqui.
    static let folgaDaLinha = 16.0 / 320

    /// O quadro só com os pixels da frente; nil quando a pose não tem nada à frente do pescoço, ou quando o quadro não
    /// é do mesmo kit do modelo (outro tamanho: arte de reserva de outra versão, que não se compara pixel a pixel).
    public static func frente(_ quadro: CGImage, modelo: CGImage, ancora: AncoraDaCabeca) -> CGImage? {
        let lado = quadro.width
        guard lado > 0, quadro.height == lado, modelo.width == lado, modelo.height == lado,
            var pixels = desenhar(lado: lado, { $0.draw(quadro, in: CGRect(x: 0, y: 0, width: lado, height: lado)) }),
            let doModelo = desenhar(lado: lado, { ctx in
                alinhar(ctx, ancora, lado: Double(lado))
                ctx.draw(modelo, in: CGRect(x: 0, y: 0, width: lado, height: lado))
            })
        else { return nil }
        let topo = Int(((linhaDaBoca + ancora.dy) * Double(lado)).rounded())
        let m = mascara(quadro: pixels, modelo: doModelo, lado: lado, topo: topo)
        guard m.contains(true) else { return nil }
        for i in 0..<(lado * lado) where !m[i] {
            for c in 0..<4 { pixels[i * 4 + c] = 0 }
        }
        return imagem(pixels, lado: lado)
    }

    /// Máscara da frente sobre RGBA8 premultiplicado (linha 0 = topo), com o modelo já alinhado.
    static func mascara(quadro: [UInt8], modelo: [UInt8], lado: Int, topo: Int) -> [Bool] {
        let total = lado * lado
        let presenteNoModelo = (0..<total).map { modelo[$0 * 4 + 3] >= alfaPresente }
        let e = max(1, Int((bordaDoContorno * Double(lado)).rounded()))
        let dentro = morfologia(presenteNoModelo, lado: lado, raio: e, dilatar: false)
        let perto = morfologia(presenteNoModelo, lado: lado, raio: e, dilatar: true)
        var m = [Bool](repeating: false, count: total)
        for i in max(0, topo) * lado..<total {
            guard quadro[i * 4 + 3] >= alfaPresente, dentro[i] == perto[i] else { continue }
            if !presenteNoModelo[i] {
                m[i] = true
                continue
            }
            var d = 0
            for c in 0..<3 { d += abs(Int(quadro[i * 4 + c]) - Int(modelo[i * 4 + c])) }
            m[i] = d > diferencaMinima
        }
        let r = max(1, Int((raioDaLimpeza * Double(lado)).rounded()))
        // Abertura: tira o fino (orla da cabeça desalinhada, ruído do render).
        let limpa = morfologia(morfologia(m, lado: lado, raio: r, dilatar: false), lado: lado, raio: r, dilatar: true)
        // Cada linha vira um trecho só, da primeira à última diferença, com folga: o que fica entre as patas
        // (teclado, queixo atrás) também vai à frente, e o acessório aparece só fora dele.
        let folga = Int((folgaDaLinha * Double(lado)).rounded())
        var trechos = [Bool](repeating: false, count: total)
        for y in 0..<lado {
            let linha = y * lado
            guard let primeira = (0..<lado).first(where: { limpa[linha + $0] }),
                let ultima = (0..<lado).last(where: { limpa[linha + $0] })
            else { continue }
            for x in max(0, primeira - folga)...min(lado - 1, ultima + folga)
            where quadro[(linha + x) * 4 + 3] >= alfaPresente {
                trechos[linha + x] = true
            }
        }
        // Uma volta de dilatação cobre a orla antialiased.
        return morfologia(trechos, lado: lado, raio: 1, dilatar: true)
    }

    /// Dilatação ou erosão por um quadrado de lado 2·raio+1, separável (linhas, depois colunas). Fora = vazio.
    static func morfologia(_ m: [Bool], lado: Int, raio: Int, dilatar: Bool) -> [Bool] {
        func passada(_ entrada: [Bool], passo: Int, paralelo: Int) -> [Bool] {
            var saida = entrada
            for linha in 0..<lado {
                for k in 0..<lado {
                    var v = !dilatar
                    for d in -raio...raio {
                        let j = k + d
                        let s = j >= 0 && j < lado && entrada[linha * paralelo + j * passo]
                        if s == dilatar {
                            v = dilatar
                            break
                        }
                    }
                    saida[linha * paralelo + k * passo] = v
                }
            }
            return saida
        }
        return passada(passada(m, passo: 1, paralelo: lado), passo: lado, paralelo: 1)
    }

    /// A mesma transformação do acessório na tela: translação · giro · escala em volta do centro (y para cima).
    private static func alinhar(_ ctx: CGContext, _ a: AncoraDaCabeca, lado l: Double) {
        let cx = a.centro.x * l
        let cy = (1 - a.centro.y) * l
        ctx.translateBy(x: cx + a.dx * l, y: cy - a.dy * l)
        ctx.rotate(by: -a.giro)
        ctx.scaleBy(x: a.escala, y: a.escala)
        ctx.translateBy(x: -cx, y: -cy)
    }

    private static func desenhar(lado: Int, _ desenho: (CGContext) -> Void) -> [UInt8]? {
        var buf = [UInt8](repeating: 0, count: lado * lado * 4)
        let ok: Bool = buf.withUnsafeMutableBytes { bytes in
            guard let espaco = CGColorSpace(name: CGColorSpace.sRGB),
                let ctx = CGContext(
                    data: bytes.baseAddress, width: lado, height: lado, bitsPerComponent: 8, bytesPerRow: lado * 4,
                    space: espaco, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            desenho(ctx)
            return true
        }
        return ok ? buf : nil
    }

    private static func imagem(_ pixels: [UInt8], lado: Int) -> CGImage? {
        guard let espaco = CGColorSpace(name: CGColorSpace.sRGB),
            let provedor = CGDataProvider(data: Data(pixels) as CFData)
        else { return nil }
        return CGImage(
            width: lado, height: lado, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: lado * 4, space: espaco,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provedor,
            decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}
