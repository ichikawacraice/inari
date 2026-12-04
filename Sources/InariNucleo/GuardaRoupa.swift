import Foundation

/// Acessório que a raposinha pode vestir na cabeça (INA-F38).
public enum Acessorio: String, Codable, Sendable, CaseIterable {
    case fone, oculos, coroa, gorro

    /// PNG em `kit/acessorios/`.
    public var arquivo: String {
        switch self {
        case .fone: "fone-de-ouvido.png"
        case .oculos: "oculos-de-leitura.png"
        case .coroa: "coroa.png"
        case .gorro: "gorro-de-dormir.png"
        }
    }
}

/// O look do dia: o acessório (nil = sem nada) e até quando vale.
public struct LookDoDia: Codable, Equatable, Sendable {
    public let acessorio: Acessorio?
    public let ate: Date

    public init(acessorio: Acessorio?, ate: Date) {
        self.acessorio = acessorio
        self.ate = ate
    }

    public func vencido(em agora: Date) -> Bool { agora >= ate }
}

public enum GuardaRoupa {
    public static let duracaoMinima: TimeInterval = 2 * 3600
    public static let duracaoMaxima: TimeInterval = 5 * 3600

    /// Pesos: nil 2, fone 3, oculos 3, coroa 1; gorro 3 só se a hora (de `calendario`) for >= 22 ou < 6.
    /// Nunca devolve o mesmo acessório de `atual`. Duração sorteada entre mín e máx, dividida por `fator` (< 1 vale 1).
    public static func sortear<G: RandomNumberGenerator>(
        em agora: Date, atual: LookDoDia?, calendario: Calendar, fator: Double, usando gerador: inout G
    ) -> LookDoDia {
        let hora = calendario.component(.hour, from: agora)
        var pesos: [(Acessorio?, Int)] = [(nil, 2), (.fone, 3), (.oculos, 3), (.coroa, 1)]
        if hora >= 22 || hora < 6 { pesos.append((.gorro, 3)) }
        if let atual { pesos.removeAll { $0.0 == atual.acessorio } }

        let total = pesos.reduce(0) { $0 + $1.1 }
        var ponto = Int.random(in: 0..<total, using: &gerador)
        var escolhido: Acessorio?
        for (acessorio, peso) in pesos {
            if ponto < peso { escolhido = acessorio; break }
            ponto -= peso
        }

        let duracao = Double.random(in: duracaoMinima...duracaoMaxima, using: &gerador) / max(fator, 1)
        return LookDoDia(acessorio: escolhido, ate: agora.addingTimeInterval(duracao))
    }

    /// nil se o arquivo faltar ou não decodificar.
    public static func carregar(_ url: URL) -> LookDoDia? {
        guard let dados = try? Data(contentsOf: url) else { return nil }
        let decodificador = JSONDecoder()
        decodificador.dateDecodingStrategy = .iso8601
        return try? decodificador.decode(LookDoDia.self, from: dados)
    }

    public static func gravar(_ look: LookDoDia, em url: URL) throws {
        let codificador = JSONEncoder()
        codificador.dateEncodingStrategy = .iso8601
        codificador.outputFormatting = [.sortedKeys]
        let dados = try codificador.encode(look)
        try escreverAtomico(url, String(decoding: dados, as: UTF8.self))
    }
}
