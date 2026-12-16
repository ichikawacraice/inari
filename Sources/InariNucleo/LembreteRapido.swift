import Foundation

/// Lembrete criado pelo operador com uma frase ("15h ligar pro João"). Mora no `agenda.json`, junto dos pedidos.
public struct LembreteRapido: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var texto: String
    public var hora: Date
    /// Venceu e está no cartão da ilha, esperando "Feito" ou "Adiar".
    public var naTela: Bool

    public init(id: UUID = UUID(), texto: String, hora: Date, naTela: Bool = false) {
        self.id = id
        self.texto = texto
        self.hora = hora
        self.naTela = naTela
    }
}

public struct LembreteInterpretado: Sendable, Equatable {
    public var hora: Date
    public var texto: String
}

public enum RecusaDoLembrete: Error, Equatable {
    case semHora, semTexto

    public var mensagem: String {
        switch self {
        case .semHora: tr("Comece pela hora: \"15h …\" ou \"em 20 min …\"", "Start with the time: \"3pm …\" or \"in 20 min …\"")
        case .semTexto: tr("Falta o que lembrar", "Missing what to remember")
        }
    }
}

/// Lê "15h ligar", "15:30 x", "às 9h x", "em 20 min x", "amanhã 9h x", "in 10 min x", "3pm x", "tomorrow 9:30 am x".
/// A hora vem sempre no começo; sem hora reconhecível recusa (nunca adivinha). Hora já passada hoje vira amanhã.
public func interpretarLembrete(_ frase: String, agora: Date, fuso: TimeZone = .current)
    -> Result<LembreteInterpretado, RecusaDoLembrete>
{
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = fuso
    var palavras = frase.split(whereSeparator: \.isWhitespace).map(String.init)
    func norm(_ i: Int) -> String {
        i < palavras.count ? palavras[i].folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) : ""
    }
    var hora: Date?
    if ["em", "in"].contains(norm(0)), let (segundos, usadas) = duracao(norm(1), norm(2)), segundos > 0 {
        hora = agora.addingTimeInterval(segundos)
        palavras.removeFirst(1 + usadas)
    } else {
        let amanha = ["amanha", "tomorrow"].contains(norm(0))
        if amanha { palavras.removeFirst() }
        if ["as", "at"].contains(norm(0)) { palavras.removeFirst() }
        if let (h, m, usadas) = horaDoDia(norm(0), norm(1)),
            let hoje = cal.date(bySettingHour: h, minute: m, second: 0, of: agora)
        {
            let dia = amanha || hoje <= agora ? 1 : 0
            hora = cal.date(byAdding: .day, value: dia, to: hoje)
            palavras.removeFirst(usadas)
        }
    }
    guard let hora else { return .failure(.semHora) }
    let texto = palavras.joined(separator: " ").trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: "-–—:,")))
    return texto.isEmpty ? .failure(.semTexto) : .success(LembreteInterpretado(hora: hora, texto: texto))
}

/// "20 min", "20min", "2 h", "1 hora", "10 minutes" → segundos e quantas palavras usou.
private func duracao(_ a: String, _ b: String) -> (TimeInterval, Int)? {
    let unidade = /(\d{1,4})(min|mins|minuto|minutos|minute|minutes|h|hr|hrs|hora|horas|hour|hours)/
    let (texto, usadas) = a.wholeMatch(of: /\d{1,4}/) != nil ? (a + b, 2) : (a, 1)
    guard let m = texto.wholeMatch(of: unidade), let n = Double(m.1) else { return nil }
    return (n * (m.2.hasPrefix("m") ? 60 : 3600), usadas)
}

/// "15h", "15h30", "15:30", "3pm", "9:30am", "9:30 am" → hora, minuto e quantas palavras usou. Número solto ("9") não vale.
private func horaDoDia(_ a: String, _ b: String) -> (Int, Int, Int)? {
    let (texto, usadas) = ["am", "pm"].contains(b) ? (a + b, 2) : (a, 1)
    guard let m = texto.wholeMatch(of: /(\d{1,2})(?:h(\d{2})?|:(\d{2})h?)?(am|pm)?/),
        m.output.0 != m.output.1 || m.4 != nil,  // precisa de "h", ":" ou am/pm
        var h = Int(m.1)
    else { return nil }
    let minuto = Int(m.2 ?? m.3 ?? "0") ?? 0
    if let periodo = m.4 {
        guard (1...12).contains(h) else { return nil }
        h = h % 12 + (periodo == "pm" ? 12 : 0)
    }
    guard (0...23).contains(h), (0...59).contains(minuto) else { return nil }
    return (h, minuto, usadas)
}
