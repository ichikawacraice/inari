import Foundation

public enum Reacao: String, Sendable, CaseIterable {
    case repouso, piscada, comemoracao, ouvindo, triste, falando, carinho, resmungo, beberAgua, alongar
    case inclinarCabeca, olharDeLado, olharPraCima
    case acenarOi, comemorarComTrofeu, brava

    /// Gestos que a raposinha faz sozinha quando está parada (ver `AgendaDoRepouso`).
    public static let gestosDeRepouso: [Reacao] = [.piscada, .inclinarCabeca, .olharDeLado, .olharPraCima]

    /// Gestos que um clique sorteia (ver `HumorDaRaposinha.clique`).
    public static let gestosDeCarinho: [Reacao] = [.carinho, .comemoracao, .acenarOi, .comemorarComTrofeu]

    private var nomeBase: String {
        switch self {
        case .repouso, .olharDeLado, .olharPraCima, .inclinarCabeca: "00-repouso"
        case .piscada: "01-piscada"
        case .comemoracao, .comemorarComTrofeu: "02-comemoracao"
        case .ouvindo: "03-ouvindo"
        case .triste: "04-triste"
        case .falando: "05-falando"
        case .carinho, .acenarOi: "06-carinho"
        case .resmungo, .brava: "07-resmungo"
        case .beberAgua: "09-beber-agua"
        case .alongar: "10-levantar-e-alongar"
        }
    }

    /// Sequência do kit que a reação toca (pasta em `Recursos/raposinha/kit/`).
    private var sequenciaDoKit: String? {
        switch self {
        case .ouvindo: "ouvindo"
        case .carinho: "carinho"
        case .resmungo, .brava: "resmungo"
        case .comemoracao: "comemoracao"
        case .acenarOi: "acenando-oi"
        case .comemorarComTrofeu: "comemorando-com-trofeu"
        case .triste: "triste"
        case .beberAgua: "bebendo-agua"
        case .alongar: "levantando-e-alongando"
        default: nil
        }
    }

    /// Duração da fala antiga (10 s); a fala nova repete ciclos de 600 ms até perto disso.
    public static let duracaoDaFalaAntiga: TimeInterval = 10

    /// Fontes da animação, em ordem de preferência: o kit primeiro, a arte antiga de reserva.
    /// `01-piscada.webp` tem três piscadas (quadros 1–14, 16–30, 32–46) e é o único WebP com
    /// recorte, que só vale para ele. A reação do kit vem da sequência (ritmo do app); o WebP
    /// antigo só entra se ela faltar.
    public var fontes: [FonteDeReacao] {
        switch self {
        case .repouso, .olharDeLado, .olharPraCima, .inclinarCabeca:
            [FonteDeReacao("v13-repouso.png"), FonteDeReacao("00-repouso.png")]
        case .piscada:
            [FonteDeReacao("v13-piscada.webp"), FonteDeReacao("01-piscada.webp", trecho: 1...14)]
        case .falando:
            [FonteDeReacao("v13-fala.webp", duracaoAlvo: Self.duracaoDaFalaAntiga), FonteDeReacao("05-falando.webp")]
        default:
            [sequenciaDoKit.map { FonteDeReacao(sequencia: $0) }, FonteDeReacao("\(nomeBase).webp")].compactMap { $0 }
        }
    }

    /// Imagens paradas (PNG) para "Reduzir movimento", em ordem de preferência.
    public var paradas: [String] {
        switch self {
        case .repouso, .olharDeLado, .olharPraCima, .inclinarCabeca: ["v13-repouso.png", "00-repouso.png"]
        case .piscada, .falando: ["v13-repouso.png", "\(nomeBase).png"]
        default:
            // A pose do kit vem do catálogo (`TocadorDeReacao.parada(reacao:url:catalogo:)`); aqui, o PNG antigo de reserva.
            ["\(nomeBase).png"]
        }
    }

    /// Gesto feito por código sobre o PNG de repouso, enquanto não há arte própria.
    public var movimento: MovimentoDeRepouso? {
        switch self {
        case .olharDeLado: .lado
        case .olharPraCima: .cima
        case .inclinarCabeca: .inclinar
        default: nil
        }
    }
}

public struct FonteDeReacao: Equatable, Sendable {
    public let arquivo: String
    /// Sequência do kit (`kit/sequencias.json`); com ela o `arquivo` é vazio.
    public let sequencia: String?
    public let trecho: ClosedRange<Int>?
    public let duracaoAlvo: TimeInterval?

    public init(_ arquivo: String, trecho: ClosedRange<Int>? = nil, duracaoAlvo: TimeInterval? = nil) {
        self.arquivo = arquivo
        self.sequencia = nil
        self.trecho = trecho
        self.duracaoAlvo = duracaoAlvo
    }

    public init(sequencia: String) {
        self.arquivo = ""
        self.sequencia = sequencia
        self.trecho = nil
        self.duracaoAlvo = nil
    }

    /// 1 sem alvo; senão max(1, round(alvo / duracaoDoCiclo)).
    public func ciclos(duracaoDoCiclo: TimeInterval) -> Int {
        guard let duracaoAlvo, duracaoDoCiclo > 0 else { return 1 }
        return max(1, Int((duracaoAlvo / duracaoDoCiclo).rounded()))
    }
}

public enum MovimentoDeRepouso: Sendable {
    case lado, cima, inclinar
}

/// Escolhe o próximo gesto do repouso e quanto esperar antes dele.
///
/// A espera conta do início do gesto anterior e é sempre maior que o gesto mais longo (~2,4 s).
/// Nunca repete o último gesto, nem o penúltimo (salvo a piscada): piscadas nunca seguidas, e
/// quatro gestos seguidos têm ao menos três tipos.
public struct AgendaDoRepouso: Sendable {
    public static let esperaMinima: TimeInterval = 6
    public static let esperaMaxima: TimeInterval = 18
    private static let pesos: [(gesto: Reacao, peso: Int)] = [
        (.piscada, 3), (.inclinarCabeca, 2), (.olharDeLado, 2), (.olharPraCima, 2),
    ]

    private var ultimos: [Reacao] = []

    public init() {}

    public mutating func proximo<G: RandomNumberGenerator>(usando gerador: inout G) -> (espera: TimeInterval, gesto: Reacao) {
        let espera = TimeInterval.random(in: Self.esperaMinima...Self.esperaMaxima, using: &gerador)
        let proibidos = ultimos.suffix(2).enumerated().filter { i, g in
            i == ultimos.suffix(2).count - 1 || g != .piscada
        }.map(\.element)
        let opcoes = Self.pesos.filter { !proibidos.contains($0.gesto) }
        var sorteio = Int.random(in: 0..<opcoes.reduce(0) { $0 + $1.peso }, using: &gerador)
        var gesto = opcoes[0].gesto
        for opcao in opcoes {
            if sorteio < opcao.peso { gesto = opcao.gesto; break }
            sorteio -= opcao.peso
        }
        ultimos = (ultimos + [gesto]).suffix(2)
        return (espera, gesto)
    }
}

/// O que a raposinha mostra: a base (ouvindo, triste, repouso) e as reações de uma vez por cima.
///
/// Birra (INA-F28): cliques demais fazem ela resmungar e ficar `.brava` por `duracaoDaBirra`,
/// contados do clique que disparou. Na birra o clique é ignorado e a brava vence a base; uma
/// reação de outro motivo (lembrete, comemoração) toca e volta à brava. Quem mostra chama
/// `tempoPassou(em:)` no `fimDaBirra`; um clique depois do fim também encerra a birra.
public struct HumorDaRaposinha: Sendable {
    private static let janelaDeCliques: TimeInterval = 0.6
    public static let duracaoDaBirra: TimeInterval = 120

    private var base: Reacao = .repouso
    private var atual: Reacao = .repouso
    private var cliques: [Date] = []
    private var haPendencia = false
    private var cotaPerto = false
    private var ultimoCarinho: Reacao?
    public private(set) var fimDaBirra: Date?

    public init() {}

    public var reacao: Reacao { atual }

    /// O que a raposinha mostra quando nada de uma vez está tocando.
    private var repousoAtual: Reacao { fimDaBirra == nil ? base : .brava }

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
        var gerador = SystemRandomNumberGenerator()
        clique(em: instante, usando: &gerador)
    }

    public mutating func clique<G: RandomNumberGenerator>(em instante: Date, usando gerador: inout G) {
        tempoPassou(em: instante)
        if fimDaBirra != nil { return }
        cliques.append(instante)
        if cliques.count > 3 { cliques.removeFirst(cliques.count - 3) }
        if cliques.count == 3, instante.timeIntervalSince(cliques[0]) <= Self.janelaDeCliques {
            cliques.removeAll()
            fimDaBirra = instante.addingTimeInterval(Self.duracaoDaBirra)
            atual = .resmungo
            return
        }
        let opcoes = Reacao.gestosDeCarinho.filter { $0 != ultimoCarinho }
        let gesto = opcoes.randomElement(using: &gerador) ?? .carinho
        ultimoCarinho = gesto
        atual = gesto
    }

    /// Encerra a birra se `instante` chegou ao fim dela; a brava parada volta à base.
    public mutating func tempoPassou(em instante: Date) {
        guard let fim = fimDaBirra, instante >= fim else { return }
        fimDaBirra = nil
        if atual == .brava { atual = base }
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
        atual = repousoAtual
    }

    /// Gesto do repouso: só acontece com a raposinha parada (pendência e cota mandam).
    public mutating func gesto(_ g: Reacao) {
        if atual == .repouso { atual = g }
    }
}
