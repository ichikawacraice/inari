import InariNucleo
import SwiftUI

struct RaposinhaView: View {
    @Binding var humor: HumorDaRaposinha
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    @State private var quadro: CGImage?

    private static let subpasta = "Recursos/raposinha"
    private static let intervaloDePiscada: Duration = .seconds(6)

    var body: some View {
        Group {
            if let quadro {
                Image(decorative: quadro, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            } else {
                Color.clear
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { humor.clique(em: Date()) }
        .task(id: humor.reacao) { await tocar(humor.reacao) }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.intervaloDePiscada)
                if Task.isCancelled { break }
                humor.horaDePiscar()
            }
        }
    }

    private func url(_ nome: String) -> URL? {
        let arquivo = nome as NSString
        return Bundle.module.url(
            forResource: arquivo.deletingPathExtension,
            withExtension: arquivo.pathExtension,
            subdirectory: Self.subpasta
        )
    }

    private func tocar(_ reacao: Reacao) async {
        if reduzirMovimento {
            if let u = url(reacao.imagemParada) { quadro = AnimacaoWebP(url: u)?.quadro(0)?.imagem }
            try? await Task.sleep(for: .seconds(1.5))
            if !Task.isCancelled { humor.animacaoTerminou() }
            return
        }
        let animacao = url(reacao.arquivo).flatMap { AnimacaoWebP(url: $0) }
        if reacao.soPose || (animacao?.quantidade ?? 0) <= 1 {
            let u = animacao != nil ? url(reacao.arquivo) : url(reacao.imagemParada)
            if let u { quadro = AnimacaoWebP(url: u)?.quadro(0)?.imagem }
            if reacao.soPose {
                try? await Task.sleep(for: .seconds(Reacao.duracaoDaPose))
                if Task.isCancelled { return }
            }
        } else if let animacao {
            for i in 0..<animacao.quantidade {
                guard let q = animacao.quadro(i) else { continue }
                quadro = q.imagem
                try? await Task.sleep(for: .seconds(q.duracao))
                if Task.isCancelled { return }
            }
        }
        if !Task.isCancelled { humor.animacaoTerminou() }
    }
}
