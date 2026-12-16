import Foundation

/// Por que o modo reunião está ligado.
public enum MotivoDaReuniao: String, Sendable, Equatable {
    case manual, tela, calendario

    /// Texto curto para a interface.
    public var texto: String {
        switch self {
        case .manual: tr("modo reunião", "meeting mode")
        case .tela: tr("tela compartilhada", "screen sharing")
        case .calendario: tr("evento do calendário", "calendar event")
        }
    }
}

/// O que o macOS diz estar em uso agora. Câmera e microfone não contam (decisão do operador, 04/12/2026).
public struct SinaisDeReuniao: Sendable, Equatable {
    /// Algum app grava ou compartilha a tela.
    public var telaCompartilhada: Bool
    /// Há um evento do calendário em curso e o ajuste `reuniaoNoEvento` está ligado.
    public var emEvento: Bool

    public init(telaCompartilhada: Bool = false, emEvento: Bool = false) {
        self.telaCompartilhada = telaCompartilhada
        self.emEvento = emEvento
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
        // `automatico` vale só para a tela; o evento já chega filtrado pelo ajuste dele.
        let motivo: MotivoDaReuniao? = automatico && sinais.telaCompartilhada ? .tela : sinais.emEvento ? .calendario : nil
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
