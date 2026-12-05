import Foundation

/// Acessório que a raposinha pode vestir na cabeça (INA-F38).
public enum Acessorio: String, Codable, Sendable, CaseIterable {
    case fone, oculos, coroa, gorro
    case gorroDeNatal, oculosEscuros, laco, cachecol, flor, bone, tiara
    case chapeuDeBruxa, chapeuDeAniversario, foneDeGatinho

    /// PNG em `kit/acessorios/` (frente e três-quartos).
    public var arquivo: String {
        switch self {
        case .fone: "fone-de-ouvido.png"
        case .oculos: "oculos-de-leitura.png"
        case .coroa: "coroa.png"
        case .gorro: "gorro-de-dormir.png"
        case .gorroDeNatal: "gorro-de-natal.png"
        case .oculosEscuros: "oculos-escuros.png"
        case .laco: "laco-na-orelha.png"
        case .cachecol: "cachecol.png"
        case .flor: "flor-na-orelha.png"
        case .bone: "bone.png"
        case .tiara: "tiara-de-estrelas.png"
        case .chapeuDeBruxa: "chapeu-de-bruxa.png"
        case .chapeuDeAniversario: "chapeu-de-aniversario.png"
        case .foneDeGatinho: "fone-de-gatinho.png"
        }
    }

    /// Só os quatro acessórios originais têm arte de perfil e de costas.
    public var temTodasAsVistas: Bool {
        switch self {
        case .fone, .oculos, .coroa, .gorro: true
        default: false
        }
    }

    public var ehFone: Bool { self == .fone || self == .foneDeGatinho }

    /// PNG do acessório na vista, ou nil se não há arte dele nela.
    public func arquivo(em vista: Vista) -> String? {
        switch vista {
        case .frente, .tresQuartosEsq, .tresQuartosDir:
            return arquivo
        case .perfilEsq, .perfilDir, .costas:
            guard temTodasAsVistas else { return nil }
            return "\(arquivo.dropLast(".png".count))-\(vista.rawValue).png"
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

    /// Pesos: nil 2, fone 3, oculos 3, coroa 1, oculosEscuros 2, bone 2, laco 2, flor 2, tiara 1,
    /// foneDeGatinho 2, chapeuDeAniversario 1. Sazonais (hora e mês de `calendario`): gorro 3 se hora >= 22 ou < 6;
    /// gorroDeNatal 4 no mês 12; chapeuDeBruxa 3 no mês 10; cachecol 2 nos meses 6, 7 e 8.
    /// Nunca devolve o mesmo acessório de `atual`. Duração sorteada entre mín e máx, dividida por `fator` (< 1 vale 1).
    public static func sortear<G: RandomNumberGenerator>(
        em agora: Date, atual: LookDoDia?, calendario: Calendar, fator: Double, usando gerador: inout G
    ) -> LookDoDia {
        let hora = calendario.component(.hour, from: agora)
        let mes = calendario.component(.month, from: agora)
        var pesos: [(Acessorio?, Int)] = [
            (nil, 2), (.fone, 3), (.oculos, 3), (.coroa, 1), (.oculosEscuros, 2), (.bone, 2),
            (.laco, 2), (.flor, 2), (.tiara, 1), (.foneDeGatinho, 2), (.chapeuDeAniversario, 1),
        ]
        if hora >= 22 || hora < 6 { pesos.append((.gorro, 3)) }
        if mes == 12 { pesos.append((.gorroDeNatal, 4)) }
        if mes == 10 { pesos.append((.chapeuDeBruxa, 3)) }
        if (6...8).contains(mes) { pesos.append((.cachecol, 2)) }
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
