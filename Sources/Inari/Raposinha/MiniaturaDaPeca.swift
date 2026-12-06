import CoreGraphics
import Foundation
import InariNucleo

/// A raposinha de referência vestindo as peças, recortada na cabeça: o ícone da Lojinha (INA-F79).
@MainActor
enum MiniaturaDaPeca {
    /// Lado do recorte, em distâncias entre os olhos da referência: pega a cabeça e as peças em volta.
    static let ladoDaMiniatura: CGFloat = 4

    private static var cache: [[Acessorio]: CGImage] = [:]

    static func imagem(_ pecas: [Acessorio]) -> CGImage? {
        let chave = RegrasDeEncaixe.ordenado(pecas)
        if let guardada = cache[chave] { return guardada }
        guard let modelo = RaposinhaView.modelo else { return nil }
        let camadas = chave.compactMap { carregar($0) }
        guard camadas.count == chave.count, let composta = CompositorDeLook.compor([modelo] + camadas) else {
            return nil
        }
        let pronta = recortar(composta, medida: RaposinhaView.referencia) ?? composta
        cache[chave] = pronta
        return pronta
    }

    private static func carregar(_ peca: Acessorio) -> CGImage? {
        guard let base = Bundle.module.resourceURL else { return nil }
        let url = base.appendingPathComponent(
            "\(RaposinhaView.subpasta)/\(RaposinhaView.pastaDosAcessorios)/\(peca.arquivo)")
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return TocadorDeReacao.parada([url.path], url: { URL(fileURLWithPath: $0) })
    }

    /// Quadrado centrado no nariz; sem nariz ou olhos medidos, o quadro inteiro (nil).
    private static func recortar(_ imagem: CGImage, medida: MedidaDaCabeca?) -> CGImage? {
        guard let medida, let nariz = medida.nariz, let esq = medida.olhoEsq, let dir = medida.olhoDir else {
            return nil
        }
        let largura = CGFloat(imagem.width), altura = CGFloat(imagem.height)
        let entreOsOlhos = hypot((dir.x - esq.x) * largura, (dir.y - esq.y) * altura)
        let lado = ladoDaMiniatura * entreOsOlhos
        guard lado > 0 else { return nil }
        let quadrado = CGRect(x: nariz.x * largura - lado / 2, y: nariz.y * altura - lado / 2, width: lado, height: lado)
        let dentro = quadrado.intersection(CGRect(x: 0, y: 0, width: largura, height: altura)).integral
        guard !dentro.isNull, dentro.width > 0, dentro.height > 0 else { return nil }
        return imagem.cropping(to: dentro)
    }
}
