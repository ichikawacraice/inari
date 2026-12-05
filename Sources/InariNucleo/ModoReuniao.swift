import Foundation

/// Por que o modo reunião está ligado.
public enum MotivoDaReuniao: String, Sendable, Equatable {
    case manual, camera, microfone, tela

    /// Texto curto para a interface.
    public var texto: String {
        switch self {
        case .manual: "modo reunião"
        case .camera: "câmera ligada"
        case .microfone: "microfone em uso"
        case .tela: "tela compartilhada"
        }
    }
}

/// O que o macOS diz estar em uso agora.
public struct SinaisDeReuniao: Sendable, Equatable {
    public var camera: Bool
    /// Bundle ids dos processos gravando pelo microfone.
    public var microfone: [String]
    /// Indicador de privacidade do sistema aceso.
    public var indicador: Bool

    public init(camera: Bool = false, microfone: [String] = [], indicador: Bool = false) {
        self.camera = camera
        self.microfone = microfone
        self.indicador = indicador
    }
}

/// Decide se há reunião, com histerese de saída para não piscar.
public struct DetectorDeReuniao: Sendable {
    /// Silêncio antes de sair do modo.
    public static let saidaApos: TimeInterval = 10
    /// Duração do modo ligado à mão.
    public static let duracaoManual: TimeInterval = 3600
    /// Tempo de um pedido pendente até a pílula pulsar.
    public static let esperaParaPulsar: TimeInterval = 300

    public private(set) var manualAte: Date?
    private var ultimoSinal: (em: Date, motivo: MotivoDaReuniao)?

    public init() {}

    public mutating func ligarManual(em agora: Date) {
        manualAte = agora.addingTimeInterval(Self.duracaoManual)
    }

    public mutating func desligarManual() {
        manualAte = nil
    }

    public mutating func avaliar(_ sinais: SinaisDeReuniao, automatico: Bool, em agora: Date) -> MotivoDaReuniao? {
        if let ate = manualAte, agora < ate { return .manual }
        guard automatico else { return nil }
        let motivo: MotivoDaReuniao? = if sinais.camera {
            .camera
        } else if !sinais.microfone.isEmpty {
            .microfone
        } else if sinais.indicador {
            .tela
        } else {
            nil
        }
        if let motivo {
            ultimoSinal = (agora, motivo)
            return motivo
        }
        if let ultimo = ultimoSinal, agora.timeIntervalSince(ultimo.em) < Self.saidaApos {
            return ultimo.motivo
        }
        return nil
    }
}

/// Algum pedido pendente espera há tempo suficiente para a pílula pulsar.
public func pedeAtencao(pedidosCriadosEm: [Date], em agora: Date) -> Bool {
    pedidosCriadosEm.contains { agora.timeIntervalSince($0) >= DetectorDeReuniao.esperaParaPulsar }
}
