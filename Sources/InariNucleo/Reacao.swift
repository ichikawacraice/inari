import Foundation

public enum Reacao: String, Sendable, CaseIterable {
    case repouso, piscada, comemoracao, ouvindo, triste, falando, carinho, resmungo

    private var numero: String {
        switch self {
        case .repouso: "00"
        case .piscada: "01"
        case .comemoracao: "02"
        case .ouvindo: "03"
        case .triste: "04"
        case .falando: "05"
        case .carinho: "06"
        case .resmungo: "07"
        }
    }

    /// Animação (WebP); o repouso é só o PNG.
    public var arquivo: String {
        self == .repouso ? "00-repouso.png" : "\(numero)-\(rawValue).webp"
    }

    /// Imagem parada (PNG) para "Reduzir movimento".
    public var imagemParada: String { "\(numero)-\(rawValue).png" }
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

    public mutating func animacaoTerminou() {
        atual = base
    }

    public mutating func horaDePiscar() {
        if atual == .repouso { atual = .piscada }
    }
}
