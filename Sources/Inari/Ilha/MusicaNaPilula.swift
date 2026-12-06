import AppKit
import InariNucleo
import SwiftUI

/// O que a pílula fechada mostra da música tocando (INA-F53).
struct MusicaNaPilula: Equatable {
    /// "Título - Artista" (só o título sem artista).
    let texto: String
    let capa: NSImage?
    /// Só as barrinhas animadas, sem o nome da música: modo reunião (discrição).
    let soBarrinhas: Bool
}

/// Capa mini e o letreiro "Título - Artista" num espaço fixo (`MedidasDoLetreiro`): o texto que não cabe rola
/// em laço contínuo (o texto, o intervalo e o texto de novo, sem pausa); com "Reduzir movimento" fica parado, cortado com reticências.
struct LetreiroDeMusica: View {
    let musica: MusicaNaPilula
    let reduzirMovimento: Bool
    let aoTocar: () -> Void

    /// Velocidade da rolagem, em pontos por segundo.
    static let velocidade: Double = 30
    /// Espaço entre o fim do texto e a cópia que entra atrás dele.
    static let intervalo: CGFloat = 28

    @State private var larguraDoTexto: CGFloat = 0

    /// Deslocamento do texto no instante `t` (segundos). No fim da volta a cópia está onde o texto começou,
    /// então voltar a zero não aparece.
    static func deslocamento(em t: Double, larguraDoTexto: CGFloat, janela: CGFloat) -> CGFloat {
        guard larguraDoTexto > janela else { return 0 }
        let volta = Double(larguraDoTexto + intervalo)
        return -CGFloat((t * velocidade).truncatingRemainder(dividingBy: volta))
    }

    var body: some View {
        HStack(spacing: MedidasDoLetreiro.folga) {
            capa
            janela
        }
        // Encostado à direita, antes dos ícones: nome curto não deixa vão depois dele (INA-F61).
        .frame(width: MedidasDoLetreiro.largura, alignment: .trailing)
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture(perform: aoTocar)
        .accessibilityAction { aoTocar() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("Tocando: \(musica.texto)", "Playing: \(musica.texto)"))
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(tr("Abre a aba Música", "Opens the Music tab"))
    }

    @ViewBuilder private var capa: some View {
        if let capa = musica.capa {
            Image(nsImage: capa).resizable().scaledToFill()
                .frame(width: MedidasDoLetreiro.capa, height: MedidasDoLetreiro.capa)
                .clipShape(RoundedRectangle(cornerRadius: 4))
        } else {
            Image(systemName: "music.note")
                .font(.system(size: 11))
                .foregroundStyle(Paleta.secundario)
                .frame(width: MedidasDoLetreiro.capa, height: MedidasDoLetreiro.capa)
        }
    }

    private var texto: some View {
        Text(musica.texto)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Paleta.texto)
            .lineLimit(1)
    }

    @ViewBuilder private var janela: some View {
        let rola = !reduzirMovimento && larguraDoTexto > MedidasDoLetreiro.janela
        Group {
            if rola {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { contexto in
                    let x = Self.deslocamento(
                        em: contexto.date.timeIntervalSinceReferenceDate, larguraDoTexto: larguraDoTexto,
                        janela: MedidasDoLetreiro.janela)
                    HStack(spacing: Self.intervalo) {
                        texto.fixedSize()
                        texto.fixedSize()
                    }
                    .offset(x: x)
                    .frame(width: MedidasDoLetreiro.janela, alignment: .leading)
                }
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0), .init(color: .black, location: 0.06),
                            .init(color: .black, location: 0.9), .init(color: .clear, location: 1),
                        ], startPoint: .leading, endPoint: .trailing))
            } else {
                texto.truncationMode(.tail)
            }
        }
        // Só o que rola ocupa a janela inteira; parado, o texto fica na própria largura (até a janela).
        .frame(width: rola ? MedidasDoLetreiro.janela : nil, alignment: .leading)
        .clipped()
        .background(
            texto.fixedSize().hidden()
                .background(GeometryReader { geo in
                    Color.clear.onAppear { larguraDoTexto = geo.size.width }
                        .onChange(of: geo.size.width) { _, nova in larguraDoTexto = nova }
                }))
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
        .accessibilityAction { aoTocar() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("Tocando: \(texto)", "Playing: \(texto)"))
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(tr("Abre a aba Música", "Opens the Music tab"))
    }
}
