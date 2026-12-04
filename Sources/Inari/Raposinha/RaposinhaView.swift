import InariNucleo
import SwiftUI

struct RaposinhaView: View {
    @Binding var humor: HumorDaRaposinha
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    @State private var quadro: CGImage?
    @State private var inclinacao: Angle = .zero
    @State private var deslocamento: CGSize = .zero
    @State private var escala: CGFloat = 1
    @State private var olharParaDireita = false

    private static let subpasta = "Recursos/raposinha"
    // Movimento por código dos gestos sem arte própria (olhar de lado, olhar para cima).
    private static let idaDoMovimento: TimeInterval = 0.4
    private static let movimentoParado: TimeInterval = 1.2
    private static let inclinacaoDoLado: Double = 7
    private static let passoDoLado: CGFloat = 4
    private static let subidaParaCima: CGFloat = 4
    private static let escalaParaCima: CGFloat = 1.03

    var body: some View {
        Group {
            if let quadro {
                Image(decorative: quadro, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .scaleEffect(escala, anchor: .bottom)
                    .rotationEffect(inclinacao, anchor: .bottom)
                    .offset(deslocamento)
            } else {
                Color.clear
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { humor.clique(em: Date()) }
        .task(id: humor.reacao) { await tocar(humor.reacao) }
        .task { await agendarGestos() }
    }

    /// Parada, a raposinha faz um gesto de vez em quando; o humor ignora se ela não está em repouso.
    private func agendarGestos() async {
        var agenda = AgendaDoRepouso()
        var gerador = SystemRandomNumberGenerator()
        while !Task.isCancelled {
            let (espera, gesto) = agenda.proximo(usando: &gerador)
            try? await Task.sleep(for: .seconds(espera))
            if Task.isCancelled { break }
            if !reduzirMovimento { humor.gesto(gesto) }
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
        defer { voltarAoLugar() }
        if let movimento = reacao.movimento, !reduzirMovimento {
            if let u = url(reacao.arquivo) { quadro = AnimacaoWebP(url: u)?.proximo()?.imagem }
            await mover(movimento)
            if !Task.isCancelled { humor.animacaoTerminou() }
            return
        }
        if reduzirMovimento {
            if let u = url(reacao.imagemParada) { quadro = AnimacaoWebP(url: u)?.proximo()?.imagem }
            try? await Task.sleep(for: .seconds(1.5))
            if !Task.isCancelled { humor.animacaoTerminou() }
            return
        }
        guard let u = url(reacao.arquivo) ?? url(reacao.imagemParada),
              let animacao = AnimacaoWebP(url: u)
        else {
            humor.animacaoTerminou()
            return
        }
        if animacao.quantidade <= 1 {
            quadro = animacao.proximo()?.imagem
        } else {
            // Trecho: compõe sem mostrar os quadros de antes (cada um é retalho do anterior).
            let trecho = reacao.trecho ?? 0...Int.max
            for _ in 0..<trecho.lowerBound { _ = animacao.proximo() }
            var indice = trecho.lowerBound
            // Desconta da espera o tempo gasto compondo, para 10 s durarem 10 s.
            var prazo = ContinuousClock.now
            while indice <= trecho.upperBound, let q = animacao.proximo() {
                indice += 1
                quadro = q.imagem
                prazo += .seconds(q.duracao)
                try? await Task.sleep(until: prazo, clock: .continuous)
                if Task.isCancelled { return }
            }
        }
        if !Task.isCancelled { humor.animacaoTerminou() }
    }

    private func mover(_ movimento: MovimentoDeRepouso) async {
        let lado: CGFloat = olharParaDireita ? 1 : -1
        if movimento == .lado { olharParaDireita.toggle() }
        withAnimation(.easeInOut(duration: Self.idaDoMovimento)) {
            switch movimento {
            case .lado:
                inclinacao = .degrees(Self.inclinacaoDoLado * lado)
                deslocamento = CGSize(width: Self.passoDoLado * lado, height: 0)
            case .cima:
                deslocamento = CGSize(width: 0, height: -Self.subidaParaCima)
                escala = Self.escalaParaCima
            }
        }
        try? await Task.sleep(for: .seconds(Self.idaDoMovimento + Self.movimentoParado))
        if Task.isCancelled { return }
        withAnimation(.easeInOut(duration: Self.idaDoMovimento)) { voltarAoLugar() }
        try? await Task.sleep(for: .seconds(Self.idaDoMovimento))
    }

    private func voltarAoLugar() {
        inclinacao = .zero
        deslocamento = .zero
        escala = 1
    }
}
