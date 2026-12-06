import CoreGraphics
import Foundation
import InariNucleo
import SwiftUI

/// A raposinha parada da pílula enquanto ela está solta (INA-F84): o quadro de repouso do kit, sem look,
/// sem reação e sem diretor. Só marca que a barra é dela; quem vive é a da janela solta (INA-F80).
@MainActor
enum IconeDaRaposinha {
    /// Lido uma vez; nil se o kit não decodificar (a pílula fica sem ela, como antes).
    static let imagem: CGImage? = {
        guard let base = Bundle.module.resourceURL else { return nil }
        let raiz = base.appendingPathComponent(RaposinhaView.subpasta)
        let catalogo = CatalogoDoKit(url: raiz.appendingPathComponent("kit/sequencias.json"))
        return TocadorDeReacao.parada(reacao: .repouso, url: { nome in
            let u = raiz.appendingPathComponent(nome)
            return FileManager.default.fileExists(atPath: u.path) ? u : nil
        }, catalogo: catalogo)
    }()
}

/// O ícone no lugar e no tamanho da raposinha da pílula; tocar abre a ilha, como na viva.
struct IconeDaRaposinhaView: View {
    var aoTocar: () -> Void

    var body: some View {
        Group {
            if let imagem = IconeDaRaposinha.imagem {
                Image(decorative: imagem, scale: 1).resizable().interpolation(.high).scaledToFit()
            } else {
                Color.clear
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: aoTocar)
        .accessibilityAction { aoTocar() }
        .accessibilityLabel(tr("Abrir a ilha", "Open the island"))
        .accessibilityAddTraits(.isButton)
    }
}
