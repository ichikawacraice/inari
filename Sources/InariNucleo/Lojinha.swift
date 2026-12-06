import Foundation

/// Uma roupa da Lojinha: as peças de um look, já válidas e ordenadas por encaixe (INA-F79).
public struct Roupa: Codable, Equatable, Hashable, Sendable {
    public let pecas: [Acessorio]

    /// Percorre as peças na ordem dada e descarta as repetidas, as que não combinam com alguma já aceita e as que
    /// passariam de `maximoDePecas` (as primeiras ganham); depois ordena por encaixe.
    public init(pecas: [Acessorio]) {
        var aceitas: [Acessorio] = []
        for p in pecas where !aceitas.contains(p) {
            guard aceitas.count < RegrasDeEncaixe.maximoDePecas,
                aceitas.allSatisfy({ RegrasDeEncaixe.combinam($0, p) })
            else { continue }
            aceitas.append(p)
        }
        self.pecas = RegrasDeEncaixe.ordenado(aceitas)
    }

    private enum Chaves: String, CodingKey { case pecas }

    /// Peça desconhecida (removida do enum) some; a roupa passa pelo `init`, que conserta o que ficou inválido.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Chaves.self)
        let nomes = try c.decode([String].self, forKey: .pecas)
        self.init(pecas: nomes.compactMap(Acessorio.init(rawValue:)))
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Chaves.self)
        try c.encode(pecas.map(\.rawValue), forKey: .pecas)
    }
}

/// As roupas que a pessoa guardou; com duas ou mais diferentes, o app reveza entre elas.
public struct Armario: Codable, Equatable, Sendable {
    public private(set) var roupas: [Roupa]

    /// O `ate` do look quando não há revezamento: nunca vence.
    public static let fixo = Date.distantFuture

    public init(roupas: [Roupa] = []) {
        var vistas = Set<Roupa>()
        self.roupas = roupas.filter { !$0.pecas.isEmpty && vistas.insert($0).inserted }
    }

    private enum Chaves: String, CodingKey { case roupas }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Chaves.self)
        self.init(roupas: try c.decode([RoupaTolerante].self, forKey: .roupas).compactMap(\.roupa))
    }

    /// Uma roupa estragada no arquivo vira nil, sem derrubar a lista inteira.
    private struct RoupaTolerante: Decodable {
        let roupa: Roupa?
        init(from decoder: Decoder) throws { roupa = try? Roupa(from: decoder) }
    }

    /// Não duplica; roupa vazia não entra (nem pelo `init`).
    public mutating func guardar(_ r: Roupa) {
        guard !r.pecas.isEmpty, !roupas.contains(r) else { return }
        roupas.append(r)
    }

    public mutating func tirar(_ r: Roupa) {
        roupas.removeAll { $0 == r }
    }

    public var reveza: Bool { Set(roupas).count >= 2 }

    /// Sorteia por igual entre as roupas diferentes da vestida; nil se não reveza ou não há candidata.
    public func proxima<G: RandomNumberGenerator>(depois atual: [Acessorio], usando gerador: inout G) -> Roupa? {
        guard reveza else { return nil }
        let vestida = RegrasDeEncaixe.ordenado(atual)
        return roupas.filter { $0.pecas != vestida }.randomElement(using: &gerador)
    }

    /// A próxima roupa com a duração sorteada entre mín e máx, dividida por `fator` (< 1 vale 1).
    public func lookDaVez<G: RandomNumberGenerator>(
        depois atual: [Acessorio], em agora: Date, fator: Double, usando gerador: inout G
    ) -> LookDoDia? {
        guard let roupa = proxima(depois: atual, usando: &gerador) else { return nil }
        let duracao =
            Double.random(in: GuardaRoupa.duracaoMinima...GuardaRoupa.duracaoMaxima, using: &gerador)
            / max(fator, 1)
        return LookDoDia(pecas: roupa.pecas, ate: agora.addingTimeInterval(duracao))
    }

    /// O que se achou no disco: separa o arquivo ausente (primeira abertura) do que não decodifica.
    public enum Leitura: Equatable, Sendable {
        case ausente, ilegivel
        case lido(Armario)
    }

    public static func ler(_ url: URL) -> Leitura {
        guard FileManager.default.fileExists(atPath: url.path) else { return .ausente }
        guard let dados = try? Data(contentsOf: url) else { return .ilegivel }
        let decodificador = JSONDecoder()
        decodificador.dateDecodingStrategy = .iso8601
        guard let armario = try? decodificador.decode(Armario.self, from: dados) else { return .ilegivel }
        return .lido(armario)
    }

    /// nil se o arquivo faltar ou não decodificar.
    public static func carregar(_ url: URL) -> Armario? {
        if case .lido(let armario) = ler(url) { return armario }
        return nil
    }

    public func gravar(em url: URL) throws {
        let codificador = JSONEncoder()
        codificador.dateEncodingStrategy = .iso8601
        codificador.outputFormatting = [.sortedKeys]
        let dados = try codificador.encode(self)
        try escreverAtomico(url, String(decoding: dados, as: UTF8.self))
    }
}

/// O provador da Lojinha: vestir e tirar peças respeitando os encaixes.
public enum Provador {
    /// Tem a peça → tira; não tem → veste (tirando as que não combinam).
    public static func alternar(_ p: Acessorio, em pecas: [Acessorio]) -> [Acessorio] {
        if pecas.contains(p) { return pecas.filter { $0 != p } }
        return RegrasDeEncaixe.vestindo(p, sobre: pecas)
    }

    /// Falso se vestir `p` deixaria passar de `maximoDePecas`.
    public static func cabe(_ p: Acessorio, em pecas: [Acessorio]) -> Bool {
        pecas.contains(p) || RegrasDeEncaixe.vestindo(p, sobre: pecas).count <= RegrasDeEncaixe.maximoDePecas
    }
}
