import Foundation

/// O que o diretor precisa saber na hora de escolher.
public struct ContextoDoDiretor: Sendable {
    public var agora: Date
    public var hora: Int
    /// Peças visíveis agora.
    public var pecas: [Acessorio]
    public var trocaPendente: Bool
    /// Mês do calendário (1 a 12), para as estações.
    public var mes: Int
    /// Ids de `CalendarioDeDatas` que valem hoje.
    public var datas: Set<String>

    /// `mes` nil vale o mês de `agora` no calendário do Mac; `datas` nil, as datas que contêm `agora` nele.
    public init(
        agora: Date, hora: Int, pecas: [Acessorio], trocaPendente: Bool, mes: Int? = nil,
        datas: Set<String>? = nil
    ) {
        self.agora = agora
        self.hora = hora
        self.pecas = pecas
        self.trocaPendente = trocaPendente
        self.mes = mes ?? Calendar.current.component(.month, from: agora)
        self.datas =
            datas
            ?? Set(
                CalendarioDeDatas.todas
                    .filter { CalendarioDeDatas.contem($0.periodo, agora, calendario: .current) }
                    .map(\.id))
    }
}

/// Escolhe o que a raposinha faz parada: sorteio ponderado com cooldown, raras e épicas espaçadas (INA-F38).
public struct DiretorDaRaposinha: Sendable {
    public static let esperaMinima: TimeInterval = 6
    public static let esperaMaxima: TimeInterval = 18
    public static let intervaloDeRara: TimeInterval = 360
    public static let intervaloDeEpica: TimeInterval = 2400

    private let catalogo: [Roteiro]
    /// Acelera esperas e cooldowns (< 1 vale 1).
    private let fator: Double
    private var ultimoUso: [String: Date] = [:]
    private var ultimoId: String?
    private var ultimaRara: Date?
    private var ultimaEpica: Date?

    public init(catalogo: [Roteiro] = CatalogoDeRoteiros.todos, fator: Double = 1) {
        self.catalogo = catalogo
        self.fator = max(fator, 1)
    }

    /// Espera até o próximo roteiro, entre o mínimo e o máximo, dividida por `fator`.
    public func espera<G: RandomNumberGenerator>(usando gerador: inout G) -> TimeInterval {
        TimeInterval.random(in: Self.esperaMinima...Self.esperaMaxima, using: &gerador) / fator
    }

    public mutating func escolher<G: RandomNumberGenerator>(_ c: ContextoDoDiretor, usando gerador: inout G) -> Roteiro {
        let elegiveis = catalogo.filter { elegivel($0, c) }
        let escolhido: Roteiro
        if c.trocaPendente, let troca = elegiveis.first(where: { $0.id == "troca-do-dia" }) {
            escolhido = troca
        } else if let sorteado = sortear(elegiveis, usando: &gerador) {
            escolhido = sorteado
        } else {
            escolhido = catalogo.first(where: { $0.id == "piscadinha" }) ?? CatalogoDeRoteiros.todos[0]
        }
        ultimoUso[escolhido.id] = c.agora
        ultimoId = escolhido.id
        switch escolhido.raridade {
        case .comum: break
        case .rara: ultimaRara = c.agora
        case .epica: ultimaEpica = c.agora
        }
        return escolhido
    }

    private func sortear<G: RandomNumberGenerator>(_ roteiros: [Roteiro], usando gerador: inout G) -> Roteiro? {
        let total = roteiros.reduce(0) { $0 + max($1.peso, 0) }
        guard total > 0 else { return nil }
        var sorteio = Int.random(in: 0..<total, using: &gerador)
        for r in roteiros {
            sorteio -= max(r.peso, 0)
            if sorteio < 0 { return r }
        }
        return nil
    }

    private func elegivel(_ r: Roteiro, _ c: ContextoDoDiretor) -> Bool {
        guard r.id != ultimoId, r.requer.allSatisfy({ vale($0, c) }) else { return false }
        if let uso = ultimoUso[r.id], c.agora.timeIntervalSince(uso) < r.cooldown / fator { return false }
        switch r.raridade {
        case .comum: return true
        case .rara: return passou(Self.intervaloDeRara, desde: ultimaRara, c.agora)
        case .epica: return passou(Self.intervaloDeEpica, desde: ultimaEpica, c.agora)
        }
    }

    private func passou(_ intervalo: TimeInterval, desde: Date?, _ agora: Date) -> Bool {
        guard let desde else { return true }
        return agora.timeIntervalSince(desde) >= intervalo / fator
    }

    private func vale(_ condicao: Condicao, _ c: ContextoDoDiretor) -> Bool {
        switch condicao {
        case .comAcessorio: !c.pecas.isEmpty
        case .semAcessorioNaCabeca: !c.pecas.contains { $0.encaixe == .topo || $0.encaixe == .ouvidos }
        case .semFone: !c.pecas.contains { $0.ehFone }
        case .deFone: c.pecas.contains { $0.ehFone }
        case .noite: c.hora >= 22 || c.hora < 6
        case .manha: c.hora >= 6 && c.hora < 11
        case .deFrio: c.pecas.contains { [.gorro, .gorroDeNatal, .cachecol, .gorroDePompom, .protetorDeOrelha].contains($0) }
        case .todasAsVistas: c.pecas.allSatisfy { $0.temTodasAsVistas }
        case .trocaPendente: c.trocaPendente
        case .almoco: c.hora >= 11 && c.hora < 14
        case .tarde: c.hora >= 14 && c.hora < 18
        case .noitinha: c.hora >= 18 && c.hora < 22
        case .escuro: c.hora >= 18 || c.hora < 6
        case .primavera: (9...11).contains(c.mes)
        case .outono: (3...5).contains(c.mes)
        case .bocaLivre: !c.pecas.contains { $0.encaixe == .boca }
        case .rostoLivre: !c.pecas.contains { $0.encaixe == .olhos || $0.encaixe == .boca }
        case .emData(let ids): !ids.isDisjoint(with: c.datas)
        }
    }
}
