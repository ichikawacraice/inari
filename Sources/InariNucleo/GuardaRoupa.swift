import Foundation

/// Acessório que a raposinha pode vestir na cabeça (INA-F38).
public enum Acessorio: String, Codable, Sendable, CaseIterable {
    case fone, oculos, coroa, gorro
    case gorroDeNatal, oculosEscuros, laco, cachecol, flor, bone, tiara
    case chapeuDeBruxa, chapeuDeAniversario, foneDeGatinho
    case oculosDeAnoNovo, mascaraDeCarnaval, serpentina, orelhasDeCoelho, chapeuDePalha, lencoXadrez
    case oculosDeCoracao
    // v1.7: topo
    case folhaDeKitsune, chapeuDeSapinho, chapeuDeMorango, boina, chapeuDeCozinheiro, chapeuDeDetetive
    case cartolaDeMagico, gorroDePompom, chapeuDePescador, aureola, chifrinhosDeDiabinho, capaceteDeObra
    case boneDeHelice, capeloDeFormatura, coroaDeFlores
    // v1.7: olhos
    case oculosDeDisfarce, oculos3d, oculosDeNatacao, oculosGatinho, monoculo, mascaraDeDormir, tapaOlhoDePirata
    case oculosDeRealidadeVirtual, curativoNaBochecha, adesivosDeCoracao
    // v1.7: boca
    case pirulito, palitinhoDeChocolate, linguaDeSogra, bolhaDeChiclete, bigodePostico, rosaNaBoca, trevoNaBoca
    case dentinhosDeVampiro
    // v1.7: ouvidos
    case protetorDeOrelha, headsetGamer, foneRetro
    // v1.7: orelha
    case brincoDeArgola, prendedorDeMorango, prendedorDeEstrela, penaNaOrelha, lapisAtrasDaOrelha, folhinhaDeOutono
    case cerejasNaOrelha, sininhoNaOrelha
    // v1.7: pescoço
    case gravataBorboleta, bandana, colarHavaiano, babador, gravata, medalhaDeOuro, colarDePerolas, capaDeHeroi
    case cracha
    // v1.8: datas (P16)
    case colarDeCoracao, chapeuPanama, cataVentoNaOrelha, lacoVerdeEAmarelo, gorroDeProgramador, gorrinhoDeSaci
    case narizDePalhaco, joaninhaNaOrelha, coleiraComPlaquinha, bandanaNaTesta, pulseiraDaAmizade

    /// PNG em `kit/acessorios/` (frente e três-quartos).
    public var arquivo: String {
        switch self {
        case .fone: "fone-de-ouvido.png"
        case .oculos: "oculos-de-leitura.png"
        case .gorro: "gorro-de-dormir.png"
        case .laco: "laco-na-orelha.png"
        case .flor: "flor-na-orelha.png"
        case .tiara: "tiara-de-estrelas.png"
        case .oculos3d: "oculos-3d.png"
        default: "\(Self.kebab(rawValue)).png"
        }
    }

    /// camelCase para kebab-case: cada maiúscula vira `-` + minúscula; dígitos ficam colados.
    private static func kebab(_ texto: String) -> String {
        texto.reduce(into: "") { saida, c in
            if c.isUppercase { saida += "-" + c.lowercased() } else { saida.append(c) }
        }
    }

    /// Onde a peça fica na raposinha; um look tem no máximo uma peça por encaixe.
    public var encaixe: Encaixe {
        switch self {
        case .coroa, .gorro, .gorroDeNatal, .bone, .tiara, .chapeuDeBruxa, .chapeuDeAniversario,
            .orelhasDeCoelho, .chapeuDePalha, .folhaDeKitsune, .chapeuDeSapinho, .chapeuDeMorango, .boina,
            .chapeuDeCozinheiro, .chapeuDeDetetive, .cartolaDeMagico, .gorroDePompom, .chapeuDePescador, .aureola,
            .chifrinhosDeDiabinho, .capaceteDeObra, .boneDeHelice, .capeloDeFormatura, .coroaDeFlores,
            .chapeuPanama, .gorroDeProgramador, .gorrinhoDeSaci, .bandanaNaTesta:
            .topo
        case .oculos, .oculosEscuros, .oculosDeAnoNovo, .mascaraDeCarnaval, .oculosDeCoracao, .oculosDeDisfarce,
            .oculos3d, .oculosDeNatacao, .oculosGatinho, .monoculo, .mascaraDeDormir, .tapaOlhoDePirata,
            .oculosDeRealidadeVirtual, .curativoNaBochecha, .adesivosDeCoracao:
            .olhos
        case .pirulito, .palitinhoDeChocolate, .linguaDeSogra, .bolhaDeChiclete, .bigodePostico, .rosaNaBoca,
            .trevoNaBoca, .dentinhosDeVampiro, .narizDePalhaco:
            .boca
        case .laco, .flor, .brincoDeArgola, .prendedorDeMorango, .prendedorDeEstrela, .penaNaOrelha,
            .lapisAtrasDaOrelha, .folhinhaDeOutono, .cerejasNaOrelha, .sininhoNaOrelha, .cataVentoNaOrelha,
            .lacoVerdeEAmarelo, .joaninhaNaOrelha, .pulseiraDaAmizade:
            .orelha
        case .cachecol, .serpentina, .lencoXadrez, .gravataBorboleta, .bandana, .colarHavaiano, .babador, .gravata,
            .medalhaDeOuro, .colarDePerolas, .capaDeHeroi, .cracha, .colarDeCoracao, .coleiraComPlaquinha:
            .pescoco
        case .fone, .foneDeGatinho, .protetorDeOrelha, .headsetGamer, .foneRetro: .ouvidos
        }
    }

    /// Desde a v1.8 toda peça tem frente, perfis e costas; vista transparente = a peça some de propósito naquele ângulo.
    public var temTodasAsVistas: Bool { true }

    public var ehFone: Bool { [.fone, .foneDeGatinho, .headsetGamer, .foneRetro].contains(self) }

    /// PNG do acessório na vista (frente e três-quartos usam o da frente; perfis e costas têm o próprio sufixo).
    public func arquivo(em vista: Vista) -> String? {
        switch vista {
        case .frente, .tresQuartosEsq, .tresQuartosDir:
            return arquivo
        case .perfilEsq, .perfilDir, .costas:
            return "\(arquivo.dropLast(".png".count))-\(vista.rawValue).png"
        }
    }
}

/// Encaixes da raposinha; a ordem dos casos é a ordem de desenho (de baixo para cima).
public enum Encaixe: String, Codable, Sendable, CaseIterable {
    case pescoco, boca, olhos, ouvidos, topo, orelha
}

public enum RegrasDeEncaixe {
    public static let incompativeis: [(Acessorio, Acessorio)] = [
        (.gorroDeNatal, .flor), (.gorro, .flor), (.foneDeGatinho, .laco), (.foneDeGatinho, .flor),
    ] + v17 + v18

    /// Pares da v1.7 medidos pela composição (docs/planos/2026-12-06-arte-v17.md).
    private static let v17: [(Acessorio, Acessorio)] = {
        let boca: [Acessorio] = [
            .pirulito, .palitinhoDeChocolate, .linguaDeSogra, .bolhaDeChiclete, .bigodePostico, .rosaNaBoca,
            .trevoNaBoca, .dentinhosDeVampiro,
        ]
        // O bigode do disfarce desce até a boca.
        var pares: [(Acessorio, Acessorio)] = boca.map { (.oculosDeDisfarce, $0) }
        // O pompom dos gorros cai em cima dessas peças da orelha.
        pares += [Acessorio.gorroDeNatal, .gorro].flatMap { g in
            [Acessorio.prendedorDeEstrela, .cerejasNaOrelha, .penaNaOrelha].map { (g, $0) }
        }
        // As orelhinhas do fone de gatinho ocupam a base da orelha.
        pares += [Acessorio.prendedorDeMorango, .prendedorDeEstrela, .lapisAtrasDaOrelha, .folhinhaDeOutono,
                  .sininhoNaOrelha].map { (.foneDeGatinho, $0) }
        // O adesivo da bochecha cai em cima do doce.
        pares += [Acessorio.curativoNaBochecha, .adesivosDeCoracao].flatMap { a in
            [Acessorio.pirulito, .rosaNaBoca, .trevoNaBoca, .linguaDeSogra].map { (a, $0) }
        }
        // A correntinha do monóculo cai sobre o pirulito, o trevo e a língua de sogra.
        pares += [Acessorio.pirulito, .trevoNaBoca, .linguaDeSogra].map { (.monoculo, $0) }
        // O palitinho sobe até a zona dos olhos e some atrás destas lentes (retoque pedido em pedidos-de-arte.md).
        pares += [Acessorio.oculosDeRealidadeVirtual, .tapaOlhoDePirata, .oculosDeNatacao, .oculosGatinho,
                  .mascaraDeDormir, .oculosDeCoracao, .oculos3d, .oculosDeAnoNovo].map { ($0, .palitinhoDeChocolate) }
        return pares
    }()

    /// Pares da v1.8 medidos pela composição (docs/planos/2026-12-06-arte-v18.md).
    private static let v18: [(Acessorio, Acessorio)] = {
        // As orelhinhas do fone de gatinho ocupam a base da orelha, como o laço e a flor.
        var pares: [(Acessorio, Acessorio)] = [
            Acessorio.cataVentoNaOrelha, .lacoVerdeEAmarelo, .joaninhaNaOrelha, .pulseiraDaAmizade,
        ].map { (.foneDeGatinho, $0) }
        // O disfarce já tem nariz; a realidade virtual e a máscara de dormir cobrem o do palhaço.
        pares += [Acessorio.oculosDeDisfarce, .oculosDeRealidadeVirtual, .mascaraDeDormir].map { (.narizDePalhaco, $0) }
        return pares
    }()

    /// Falso no mesmo encaixe, em ouvidos × topo (o arco passa por cima da cabeça) e nos pares incompatíveis.
    public static func combinam(_ a: Acessorio, _ b: Acessorio) -> Bool {
        if a.encaixe == b.encaixe { return false }
        if Set([a.encaixe, b.encaixe]) == [.topo, .ouvidos] { return false }
        return !incompativeis.contains { ($0.0 == a && $0.1 == b) || ($0.0 == b && $0.1 == a) }
    }

    public static let maximoDePecas = 3

    /// No máximo `maximoDePecas` peças e todos os pares combinam.
    public static func valido(_ pecas: [Acessorio]) -> Bool {
        guard pecas.count <= maximoDePecas else { return false }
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
