import Foundation

public enum Reacao: String, Sendable, CaseIterable {
    case repouso, piscada, comemoracao, ouvindo, triste, falando, carinho, resmungo, beberAgua, alongar

    /// Segundos que a pose parada fica na tela antes de voltar à base.
    public static let duracaoDaPose: TimeInterval = 3

    private var nomeBase: String {
        switch self {
        case .repouso: "00-repouso"
        case .piscada: "01-piscada"
        case .comemoracao: "02-comemoracao"
        case .ouvindo: "03-ouvindo"
        case .triste: "04-triste"
        case .falando: "05-falando"
        case .carinho: "06-carinho"
        case .resmungo: "07-resmungo"
        case .beberAgua: "09-beber-agua"
        case .alongar: "10-levantar-e-alongar"
        }
    }

    /// Só imagem parada, segurada por `duracaoDaPose` (a animação do alongar será refeita).
    public var soPose: Bool { self == .alongar }

    /// Animação (WebP); repouso e pose são só o PNG.
    public var arquivo: String {
        (self == .repouso || soPose) ? "\(nomeBase).png" : "\(nomeBase).webp"
    }

    /// Imagem parada (PNG) para "Reduzir movimento".
    public var imagemParada: String { "\(nomeBase).png" }
}

public struct HumorDaRaposinha: Sendable {
    private static let janelaDeCliques: TimeInterval = 0.6

    private var base: Reacao = .repouso
    private var atual: Reacao = .repouso
    private var cliques: [Date] = []
    private var haPendencia = false
    private var cotaPerto = false

    public init() {}

    public var reacao: Reacao { atual }

    public mutating func pendenciasMudaram(para n: Int) {
        haPendencia = n > 0
        recalcularBase()
    }

    /// A cota da conta ativa chegou perto do fim (ou deixou de estar).
    public mutating func cotaMudou(perto: Bool) {
        cotaPerto = perto
        recalcularBase()
    }

    private mutating func recalcularBase() {
        let nova: Reacao = haPendencia ? .ouvindo : (cotaPerto ? .triste : .repouso)
        let estavaNaBase = atual == base
        base = nova
        if estavaNaBase { atual = nova }
    }

    public mutating func clique(em instante: Date) {
        cliques.append(instante)
        if cliques.count > 3 { cliques.removeFirst(cliques.count - 3) }
        if cliques.count == 3, instante.timeIntervalSince(cliques[0]) <= Self.janelaDeCliques {
            cliques.removeAll()
            atual = .resmungo
        } else {
            atual = .carinho
        }
    }

    /// Chegou um lembrete: bebe água ou alonga, e depois volta à base.
    public mutating func lembreteChegou(_ tipo: TipoDeLembrete) {
        atual = tipo == .agua ? .beberAgua : .alongar
    }

    /// "Bebi" / "Alonguei".
    public mutating func lembreteConfirmado() {
        atual = .comemoracao
    }

    public mutating func animacaoTerminou() {
        atual = base
    }

    public mutating func horaDePiscar() {
        if atual == .repouso { atual = .piscada }
    }
}
