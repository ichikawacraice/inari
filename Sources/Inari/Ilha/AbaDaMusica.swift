import AppKit
import InariNucleo
import SwiftUI

/// A aba "Música" (INA-F53): capa, título, artista, álbum, progresso e os três controles.
struct AbaDaMusica: View {
    let faixa: FaixaTocando
    let capa: NSImage?
    let icone: NSImage?
    let nomeDoApp: String?
    let aoAnterior: () -> Void
    let aoTocarPausar: () -> Void
    let aoProxima: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 14) {
                imagem
                textos
            }
            if faixa.duracao != nil { progresso }
            controles
        }
    }

    private var imagem: some View {
        Group {
            if let capa {
                Image(nsImage: capa).resizable().scaledToFill()
            } else if let icone {
                Image(nsImage: icone).resizable().scaledToFit()
            } else {
                ZStack {
                    Paleta.capsulaDaAba
                    Image(systemName: "music.note").font(.system(size: 44)).foregroundStyle(Paleta.secundario)
                }
            }
        }
        .frame(width: 120, height: 120)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .accessibilityHidden(true)
    }

    private var textos: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(faixa.titulo).font(.system(size: 16, weight: .bold)).foregroundStyle(Paleta.texto)
                .lineLimit(2)
            Text(faixa.artista).font(.system(size: 13)).foregroundStyle(Paleta.secundario).lineLimit(1)
            if !faixa.album.isEmpty {
                Text(faixa.album).font(.system(size: 12)).foregroundStyle(Paleta.secundario).lineLimit(1)
            }
            if let nomeDoApp {
                Text(tr("no \(nomeDoApp)", "on \(nomeDoApp)")).font(.system(size: 11)).foregroundStyle(Paleta.secundario).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var progresso: some View {
        TimelineView(.periodic(from: .now, by: 1)) { contexto in
            let duracao = faixa.duracao ?? 0
            let posicao = faixa.progresso(em: contexto.date) ?? 0
            VStack(spacing: 4) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Paleta.capsulaDaAba)
                        Capsule().fill(Paleta.laranja)
                            .frame(width: duracao > 0 ? geo.size.width * min(max(posicao / duracao, 0), 1) : 0)
                    }
                }
                .frame(height: 4)
                HStack {
                    Text(Self.tempo(posicao))
                    Spacer(minLength: 0)
                    Text(Self.tempo(duracao))
                }
                .font(.system(size: 11).monospacedDigit()).foregroundStyle(Paleta.secundario)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(tr("Progresso", "Progress"))
            .accessibilityValue(tr("\(Self.tempo(posicao)) de \(Self.tempo(duracao))", "\(Self.tempo(posicao)) of \(Self.tempo(duracao))"))
        }
    }

    private var controles: some View {
        HStack(spacing: 8) {
            Spacer(minLength: 0)
            botao("backward.fill", tr("Anterior", "Previous"), aoAnterior)
            botao(faixa.tocando ? "pause.fill" : "play.fill", faixa.tocando ? tr("Pausar", "Pause") : tr("Tocar", "Play"), aoTocarPausar)
            botao("forward.fill", tr("Próxima", "Next"), aoProxima)
            Spacer(minLength: 0)
        }
    }

    private func botao(_ simbolo: String, _ rotulo: String, _ acao: @escaping () -> Void) -> some View {
        Button(action: acao) {
            Image(systemName: simbolo).font(.system(size: 20)).foregroundStyle(Paleta.texto)
                .frame(width: 44, height: 36).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(rotulo)
    }

    /// `m:ss`.
    static func tempo(_ segundos: TimeInterval) -> String {
        let total = max(0, Int(segundos))
        return "\(total / 60):" + String(format: "%02d", total % 60)
    }
}
