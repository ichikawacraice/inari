import AppKit
import SwiftUI

/// O que a pílula fechada mostra da música tocando (INA-F53).
struct MusicaNaPilula: Equatable {
    /// "título · artista" (só o título sem artista).
    let texto: String
    let capa: NSImage?
    /// Só as barrinhas animadas: há título de aviso na pílula ou o modo reunião está ligado.
    let soBarrinhas: Bool
}

/// Capa mini de 16×16 (ou a nota musical sem capa) e o texto, no lugar do título da pílula.
struct MusicaNaPilulaView: View {
    let musica: MusicaNaPilula
    let notch: CGFloat
    let aoTocar: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            Group {
                if let capa = musica.capa {
                    Image(nsImage: capa).resizable().scaledToFill()
                        .frame(width: 16, height: 16)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                } else {
                    Image(systemName: "music.note")
                        .font(.system(size: 11))
                        .foregroundStyle(Paleta.secundario)
                        .frame(width: 16, height: 16)
                }
            }
            Text(musica.texto)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Paleta.texto)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .frame(maxWidth: .infinity, alignment: notch > 0 ? .trailing : .leading)
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture(perform: aoTocar)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tocando: \(musica.texto)")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Abre a aba Música")
    }
}

/// Três barras de 2,5 pt, até 12 pt de altura, em fases diferentes (~0,9 s por ciclo); paradas com "Reduzir movimento".
struct BarrinhasDeMusica: View {
    let texto: String
    let reduzirMovimento: Bool
    let aoTocar: () -> Void

    private static let fases: [Double] = [0, 0.33, 0.66]
    private static let ciclo: Double = 0.9

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: reduzirMovimento)) { contexto in
            let t = contexto.date.timeIntervalSinceReferenceDate / Self.ciclo
            HStack(alignment: .center, spacing: 2) {
                ForEach(Self.fases.indices, id: \.self) { i in
                    let altura = reduzirMovimento ? 8 : 4 + 8 * abs(sin((t + Self.fases[i]) * .pi))
                    RoundedRectangle(cornerRadius: 1).fill(Paleta.secundario)
                        .frame(width: 2.5, height: altura)
                }
            }
            .frame(width: 12, height: 12)
        }
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture(perform: aoTocar)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tocando: \(texto)")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Abre a aba Música")
    }
}
