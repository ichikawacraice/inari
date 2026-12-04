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
    @State private var suave = false

    private static let subpasta = "Recursos/raposinha"
    private static let catalogo = Bundle.module.resourceURL.flatMap {
        CatalogoDoKit(url: $0.appendingPathComponent("\(subpasta)/kit/sequencias.json"))
    }
    /// Dissolve entre os quadros de uma sequência PNG do kit.
    private static let dissolve: TimeInterval = 0.12
    /// Folga para o despertar do fim da birra não chegar antes do instante.
    private static let folgaDoDespertar: TimeInterval = 0.05
    // Movimento por código dos gestos sem arte própria (olhar de lado, olhar para cima).
    private static let idaDoMovimento: TimeInterval = 0.4
    private static let idaDaInclinacao: TimeInterval = 0.5
    private static let inclinacaoDaCabeca: Double = 9
    private static let movimentoParado: TimeInterval = 1.2
    private static let inclinacaoDoLado: Double = 7
    private static let passoDoLado: CGFloat = 4
    private static let subidaParaCima: CGFloat = 4
    private static let escalaParaCima: CGFloat = 1.03

    var body: some View {
        Group {
            if let quadro {
                // Corpo vivo por baixo; os gestos (INA-F17) se somam por cima.
                CorpoVivoView(
                    quadro: quadro, reduzirMovimento: reduzirMovimento,
                    transicao: suave && !reduzirMovimento ? Self.dissolve : 0
                )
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
        .task(id: humor.fimDaBirra) { await esperarFimDaBirra() }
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

    /// Acorda o humor quando a birra completa os 2 min (INA-F28).
    private func esperarFimDaBirra() async {
        guard let fim = humor.fimDaBirra else { return }
        try? await Task.sleep(for: .seconds(max(0, fim.timeIntervalSinceNow) + Self.folgaDoDespertar))
        if !Task.isCancelled { humor.tempoPassou(em: Date()) }
    }

    /// Resolve arquivo ou pasta de `Recursos/raposinha/`, com subpasta (`kit/carinho/07.png`).
    private func url(_ nome: String) -> URL? {
        guard let base = Bundle.module.resourceURL else { return nil }
        let u = base.appendingPathComponent("\(Self.subpasta)/\(nome)")
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }

    private func tocar(_ reacao: Reacao) async {
        defer { voltarAoLugar() }
        suave = false
        if reacao == .brava {
            // Cara de brava parada: fica até o humor trocar a reação (fim da birra ou outro evento).
            if let parada = TocadorDeReacao.parada(reacao: reacao, url: url, catalogo: Self.catalogo) { quadro = parada }
            return
        }
        if let movimento = reacao.movimento, !reduzirMovimento {
            if let aberta = TocadorDeReacao.abrir(reacao.fontes, url: url, catalogo: Self.catalogo) {
                quadro = aberta.quadros.proximo()?.imagem
            }
            await mover(movimento)
            if !Task.isCancelled { humor.animacaoTerminou() }
            return
        }
        if reduzirMovimento {
            quadro = TocadorDeReacao.parada(reacao: reacao, url: url, catalogo: Self.catalogo)
            try? await Task.sleep(for: .seconds(1.5))
            if !Task.isCancelled { humor.animacaoTerminou() }
            return
        }
        guard let aberta = TocadorDeReacao.abrir(reacao.fontes, url: url, catalogo: Self.catalogo) else {
            // Sem animação que decodifique: a imagem parada, como antes.
            if let parada = TocadorDeReacao.parada(reacao: reacao, url: url, catalogo: Self.catalogo) { quadro = parada }
            humor.animacaoTerminou()
            return
        }
        suave = aberta.suave
        let terminou = await TocadorDeReacao.tocar(aberta) { quadro = $0 }
        if terminou, !Task.isCancelled { humor.animacaoTerminou() }
    }

    private func mover(_ movimento: MovimentoDeRepouso) async {
        let lado: CGFloat = olharParaDireita ? 1 : -1
        if movimento == .lado || movimento == .inclinar { olharParaDireita.toggle() }
        let ida = movimento == .inclinar ? Self.idaDaInclinacao : Self.idaDoMovimento
        withAnimation(.easeInOut(duration: ida)) {
            switch movimento {
            case .lado:
                inclinacao = .degrees(Self.inclinacaoDoLado * lado)
                deslocamento = CGSize(width: Self.passoDoLado * lado, height: 0)
            case .inclinar:
                inclinacao = .degrees(Self.inclinacaoDaCabeca * lado)
            case .cima:
                deslocamento = CGSize(width: 0, height: -Self.subidaParaCima)
                escala = Self.escalaParaCima
            }
        }
        try? await Task.sleep(for: .seconds(ida + Self.movimentoParado))
        if Task.isCancelled { return }
        withAnimation(.easeInOut(duration: ida)) { voltarAoLugar() }
        try? await Task.sleep(for: .seconds(ida))
    }

    private func voltarAoLugar() {
        inclinacao = .zero
        deslocamento = .zero
        escala = 1
    }
}
