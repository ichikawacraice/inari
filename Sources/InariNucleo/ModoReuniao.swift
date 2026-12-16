import Foundation

/// Por que o modo reunião está ligado.
public enum MotivoDaReuniao: String, Sendable, Equatable {
    case manual, tela, calendario
    /// Foco ligado pelo operador: segura os avisos como a reunião, mas sem véu e deixando perguntas passarem.
    case foco

    /// Texto curto para a interface.
    public var texto: String {
        switch self {
        case .manual: tr("modo reunião", "meeting mode")
        case .tela: tr("tela compartilhada", "screen sharing")
        case .calendario: tr("evento do calendário", "calendar event")
        case .foco: tr("foco", "focus")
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
    /// Fim do Foco. Corre no relógio de parede: uma reunião no meio não pausa, só passa na frente.
    public private(set) var focoAte: Date?
    private var ultimoSinal: (em: Date, motivo: MotivoDaReuniao)?

    public init() {}

    public mutating func ligarManual(em agora: Date) {
        manualAte = agora.addingTimeInterval(Self.duracaoManual)
    }

    public mutating func desligarManual() {
        manualAte = nil
    }

    public mutating func ligarFoco(minutos: Int, em agora: Date) {
        focoAte = agora.addingTimeInterval(TimeInterval(minutos * 60))
    }

    /// Encerra o Foco se ele estava ligado (prazo vencido ou `antes`, pelo botão). Devolve `true` uma vez só.
    public mutating func encerrarFoco(antes: Bool = false, em agora: Date) -> Bool {
        guard let ate = focoAte, antes || agora >= ate else { return false }
        focoAte = nil
        return true
    }

    /// Prioridade: manual, tela, calendário (com a histerese de saída) e por último o Foco.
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
        if let ate = focoAte, agora < ate { return .foco }
        return nil
    }
}

/// Algum pedido pendente espera há tempo suficiente para a pílula pulsar.
public func pedeAtencao(pedidosCriadosEm: [Date], em agora: Date) -> Bool {
    pedidosCriadosEm.contains { agora.timeIntervalSince($0) >= DetectorDeReuniao.esperaParaPulsar }
}

/// O que chegou durante um Foco, para o cartão do fim.
public struct ResumoDoFoco: Sendable, Equatable {
    public var avisos = 0
    public var perguntas = 0

    public init(avisos: Int = 0, perguntas: Int = 0) {
        self.avisos = avisos
        self.perguntas = perguntas
    }

    /// Durações oferecidas nos ajustes, em minutos.
    public static let duracoes = [15, 25, 50]

    /// "Foco encerrado: chegaram 3 avisos, 1 pergunta".
    public var texto: String {
        let a = avisos == 1 ? tr("1 aviso", "1 alert") : tr("\(avisos) avisos", "\(avisos) alerts")
        let p = perguntas == 1 ? tr("1 pergunta", "1 question") : tr("\(perguntas) perguntas", "\(perguntas) questions")
        return tr("Foco encerrado: chegaram \(a), \(p)", "Focus over: \(a), \(p) came in")
    }
}
