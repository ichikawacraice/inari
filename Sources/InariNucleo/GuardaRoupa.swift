import Foundation

/// Acessório que a raposinha pode vestir na cabeça (INA-F38).
public enum Acessorio: String, Codable, Sendable, CaseIterable {
    case fone, oculos, coroa, gorro
    case gorroDeNatal, oculosEscuros, laco, cachecol, flor, bone, tiara
    case chapeuDeBruxa, chapeuDeAniversario, foneDeGatinho
    case oculosDeAnoNovo, mascaraDeCarnaval, serpentina, orelhasDeCoelho, chapeuDePalha, lencoXadrez
    case oculosDeCoracao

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
        case .oculosDeAnoNovo: "oculos-de-ano-novo.png"
        case .mascaraDeCarnaval: "mascara-de-carnaval.png"
        case .serpentina: "serpentina.png"
        case .orelhasDeCoelho: "orelhas-de-coelho.png"
        case .chapeuDePalha: "chapeu-de-palha.png"
        case .lencoXadrez: "lenco-xadrez.png"
        case .oculosDeCoracao: "oculos-de-coracao.png"
        }
    }

    /// Onde a peça fica na raposinha; um look tem no máximo uma peça por encaixe.
    public var encaixe: Encaixe {
        switch self {
        case .coroa, .gorro, .gorroDeNatal, .bone, .tiara, .chapeuDeBruxa, .chapeuDeAniversario,
            .orelhasDeCoelho, .chapeuDePalha:
            .topo
        case .oculos, .oculosEscuros, .oculosDeAnoNovo, .mascaraDeCarnaval, .oculosDeCoracao: .olhos
        case .laco, .flor: .orelha
        case .cachecol, .serpentina, .lencoXadrez: .pescoco
        case .fone, .foneDeGatinho: .ouvidos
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

/// Encaixes da raposinha; a ordem dos casos é a ordem de desenho (de baixo para cima).
public enum Encaixe: String, Codable, Sendable, CaseIterable {
    case pescoco, olhos, ouvidos, topo, orelha
}

public enum RegrasDeEncaixe {
    public static let incompativeis: [(Acessorio, Acessorio)] = [
        (.gorroDeNatal, .flor), (.gorro, .flor), (.foneDeGatinho, .laco), (.foneDeGatinho, .flor),
    ]

    /// Falso no mesmo encaixe, em ouvidos × topo (o arco passa por cima da cabeça) e nos pares incompatíveis.
    public static func combinam(_ a: Acessorio, _ b: Acessorio) -> Bool {
        if a.encaixe == b.encaixe { return false }
        if Set([a.encaixe, b.encaixe]) == [.topo, .ouvidos] { return false }
        return !incompativeis.contains { ($0.0 == a && $0.1 == b) || ($0.0 == b && $0.1 == a) }
    }

    /// No máximo duas peças e todos os pares combinam.
    public static func valido(_ pecas: [Acessorio]) -> Bool {
        guard pecas.count <= 2 else { return false }
        for i in pecas.indices {
            for j in pecas.indices where j > i {
                if !combinam(pecas[i], pecas[j]) { return false }
            }
        }
        return true
    }

    public static func ordenado(_ pecas: [Acessorio]) -> [Acessorio] {
        func posicao(_ p: Acessorio) -> Int { Encaixe.allCases.firstIndex(of: p.encaixe) ?? 0 }
        return pecas.enumerated().sorted {
            (posicao($0.element), $0.offset) < (posicao($1.element), $1.offset)
        }.map(\.element)
    }

    /// Tira as peças que não combinam com `peca`, acrescenta `peca` e ordena.
    public static func vestindo(_ peca: Acessorio, sobre pecas: [Acessorio]) -> [Acessorio] {
        ordenado(pecas.filter { combinam($0, peca) } + [peca])
    }
}

/// O look do dia: as peças (vazio = sem nada), ordenadas por encaixe, e até quando vale.
public struct LookDoDia: Codable, Equatable, Sendable {
    public let pecas: [Acessorio]
    public let ate: Date

    public init(pecas: [Acessorio], ate: Date) {
        self.pecas = RegrasDeEncaixe.ordenado(pecas)
        self.ate = ate
    }

    public init(acessorio: Acessorio?, ate: Date) {
        self.init(pecas: acessorio.map { [$0] } ?? [], ate: ate)
    }

    private enum Chaves: String, CodingKey { case pecas, acessorio, ate }

    /// Lê `pecas`; sem ela, a chave antiga `acessorio` (opcional) vira `[a]` ou `[]`.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Chaves.self)
        let ate = try c.decode(Date.self, forKey: .ate)
        if let pecas = try c.decodeIfPresent([Acessorio].self, forKey: .pecas) {
            self.init(pecas: pecas, ate: ate)
        } else {
            self.init(acessorio: try c.decodeIfPresent(Acessorio.self, forKey: .acessorio), ate: ate)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Chaves.self)
        try c.encode(pecas, forKey: .pecas)
        try c.encode(ate, forKey: .ate)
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
        if let atual { pesos.removeAll { $0.0 == atual.pecas.first } }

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
