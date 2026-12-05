import Foundation

/// A faixa que o sistema diz estar tocando (ou pausada).
public struct FaixaTocando: Sendable, Equatable {
    public var titulo: String
    public var artista: String
    public var album: String
    public var tocando: Bool
    public var pid: Int32
    public var id: String
    public var capa: Data?
    /// Duração da faixa, em segundos.
    public var duracao: TimeInterval?
    /// Posição na faixa, em segundos, no `instante`.
    public var decorrido: TimeInterval?
    /// Quando o `decorrido` foi medido.
    public var instante: Date?

    public init(
        titulo: String, artista: String, album: String = "", tocando: Bool = false,
        pid: Int32 = 0, id: String = "", capa: Data? = nil,
        duracao: TimeInterval? = nil, decorrido: TimeInterval? = nil, instante: Date? = nil
    ) {
        self.titulo = titulo
        self.artista = artista
        self.album = album
        self.tocando = tocando
        self.pid = pid
        self.id = id
        self.capa = capa
        self.duracao = duracao
        self.decorrido = decorrido
        self.instante = instante
    }

    /// Posição na faixa em `agora`: anda só tocando, limitada a [0, duração].
    public func progresso(em agora: Date) -> TimeInterval? {
        guard let decorrido else { return nil }
        var valor = decorrido
        if tocando, let instante { valor += agora.timeIntervalSince(instante) }
        valor = max(0, valor)
        if let duracao { valor = min(valor, duracao) }
        return valor
    }
}

/// Lê a faixa vinda do processo da mídia ou das notificações do Music/Spotify.
public enum LeituraDaMidia {
    /// Capa maior que isto (bytes) é descartada.
    public static let capaMaxima = 1_000_000

    private struct Linha: Decodable {
        var titulo: String?
        var artista: String?
        var album: String?
        var tocando: Bool?
        var pid: Int32?
        var id: String?
        var capa: String?
        var duracao: Double?
        var decorrido: Double?
        var instante: Double?
    }

    /// `nil` quando não há nada tocando; lança com JSON inválido.
    public static func decodificar(_ linha: Data) throws -> FaixaTocando? {
        let l = try JSONDecoder().decode(Linha.self, from: linha)
        let titulo = l.titulo ?? ""
        let artista = l.artista ?? ""
        if titulo.isEmpty && artista.isEmpty { return nil }
        var capa: Data?
        if let base64 = l.capa, let dados = Data(base64Encoded: base64), dados.count <= capaMaxima {
            capa = dados
        }
        return FaixaTocando(
            titulo: titulo, artista: artista, album: l.album ?? "", tocando: l.tocando ?? false,
            pid: l.pid ?? 0, id: l.id ?? "", capa: capa,
            duracao: l.duracao, decorrido: l.decorrido,
            instante: l.instante.map { Date(timeIntervalSince1970: $0) }
        )
    }

    /// Faixa a partir de uma notificação do Music/Spotify; `nil` parada ou sem estado.
    public static func deNotificacao(_ info: [AnyHashable: Any]) -> FaixaTocando? {
        let tocando: Bool
        switch info["Player State"] as? String {
        case "Playing": tocando = true
        case "Paused": tocando = false
        default: return nil
        }
        let id = (info["Track ID"] as? String) ?? (info["PersistentID"].map { "\($0)" } ?? "")
        return FaixaTocando(
            titulo: info["Name"] as? String ?? "", artista: info["Artist"] as? String ?? "",
            album: info["Album"] as? String ?? "", tocando: tocando, id: id
        )
    }
}

/// O que a interface mostra da música agora.
public struct SituacaoDaMusica: Sendable, Equatable {
    public var faixa: FaixaTocando?
    public var tocando: Bool
    public var dancando: Bool

    public init(faixa: FaixaTocando?, tocando: Bool, dancando: Bool) {
        self.faixa = faixa
        self.tocando = tocando
        self.dancando = dancando
    }

    public static let nada = SituacaoDaMusica(faixa: nil, tocando: false, dancando: false)
}

/// Decide o que mostrar da música, com histerese para pausas curtas e fonte que some.
public struct DetectorDeMusica: Sendable {
    /// Tempo sem tocar até a raposinha parar de dançar.
    public static let saidaDoFone: TimeInterval = 10
    /// Tempo que a faixa pausada fica no cartão.
    public static let pausadaNoCartao: TimeInterval = 300

    private var ultimoTocando: Date?
    private var pausadaVistaEm: Date?

    public init() {}

    public mutating func avaliar(_ faixa: FaixaTocando?, ligado: Bool, em agora: Date) -> SituacaoDaMusica {
        guard ligado else {
            ultimoTocando = nil
            pausadaVistaEm = nil
            return .nada
        }
        if faixa?.tocando == true {
            ultimoTocando = agora
            pausadaVistaEm = nil
        } else if faixa != nil {
            if ultimoTocando == nil, pausadaVistaEm == nil { pausadaVistaEm = agora }
        } else {
            pausadaVistaEm = nil
        }
        let dancando = ultimoTocando.map { agora.timeIntervalSince($0) < Self.saidaDoFone } ?? false
        var mostrada = faixa
        if let f = faixa, !f.tocando {
            let referencia = ultimoTocando ?? pausadaVistaEm ?? agora
            if agora.timeIntervalSince(referencia) >= Self.pausadaNoCartao { mostrada = nil }
        }
        return SituacaoDaMusica(faixa: mostrada, tocando: mostrada?.tocando == true, dancando: dancando)
    }
}
