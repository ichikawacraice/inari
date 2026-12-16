import Foundation

/// Um evento do Calendário do Mac, já filtrado: com horário, não recusado, com participantes ou link.
public struct EventoDoCalendario: Sendable, Equatable, Identifiable {
    /// `eventIdentifier` mais o início: as ocorrências de um evento repetido dividem o identificador.
    public let id: String
    public let titulo: String
    public let inicio: Date
    public let fim: Date
    public let participantes: [String]
    /// Link de Meet, Zoom ou Teams; `nil` sem link (o cartão fica sem o botão Entrar).
    public let link: URL?

    public init(id: String, titulo: String, inicio: Date, fim: Date, participantes: [String] = [], link: URL? = nil) {
        self.id = id
        self.titulo = titulo
        self.inicio = inicio
        self.fim = fim
        self.participantes = participantes
        self.link = link
    }
}

/// O primeiro link de Meet, Zoom ou Teams nos textos, na ordem dada (URL do evento, notas, local).
public func linkDeReuniao(em textos: [String?]) -> URL? {
    for texto in textos.compactMap({ $0 }) {
        let faixa = NSRange(texto.startIndex..., in: texto)
        guard let achado = padraoDeLink.firstMatch(in: texto, range: faixa),
              let r = Range(achado.range, in: texto)
        else { continue }
        var link = String(texto[r])
        // Pontuação colada ao fim da frase não faz parte do link.
        while let ultimo = link.last, ".,;:)]>\"'".contains(ultimo) { link.removeLast() }
        if !link.lowercased().hasPrefix("http") { link = "https://" + link }
        if let url = URL(string: link) { return url }
    }
    return nil
}

private nonisolated(unsafe) let padraoDeLink = try! NSRegularExpression(
    pattern: #"(?:https?://)?(?:meet\.google\.com/[a-z0-9-]+|(?:[a-z0-9-]+\.)*zoom\.us/(?:j|my|w|wc/join)/[^\s<>"]+|teams\.microsoft\.com/l/meetup-join/[^\s<>"]+|teams\.live\.com/meet/[^\s<>"]+)"#,
    options: [.caseInsensitive])

/// Um cartão de reunião: o evento e quantos minutos faltavam quando ele venceu (10 e 1 na hora certa).
public struct AvisoDeReuniao: Sendable, Equatable, Identifiable {
    public let evento: EventoDoCalendario
    public let minutos: Int
    public var id: String { evento.id }

    public init(evento: EventoDoCalendario, minutos: Int) {
        self.evento = evento
        self.minutos = minutos
    }
}

/// Decide quando cada evento avisa. Cada marco (10 e 1 min antes) avisa uma vez; atrasado (Mac dormindo,
/// app aberto em cima da hora), avisa só o marco mais perto do início.
public struct VigiaDeReunioes: Sendable {
    public static let marcos = [10, 1]
    private var avisados: Set<String> = []

    public init() {}

    /// Os avisos que venceram desde a última chamada, um por evento.
    public mutating func vencidos(_ eventos: [EventoDoCalendario], agora: Date) -> [AvisoDeReuniao] {
        eventos.compactMap { evento in
            guard agora < evento.inicio else { return nil }
            let vencidos = Self.marcos.filter { agora >= evento.inicio.addingTimeInterval(-Double($0) * 60) }
            guard let marco = vencidos.min(), !avisados.contains("\(evento.id)#\(marco)") else { return nil }
            for m in vencidos { avisados.insert("\(evento.id)#\(m)") }
            // Os minutos que faltam de fato: atrasado, o cartão não diz "em 10 min" a 3 min do início.
            let faltam = Int((evento.inicio.timeIntervalSince(agora) / 60).rounded(.up))
            return AvisoDeReuniao(evento: evento, minutos: max(faltam, 1))
        }
    }
}

/// O evento acontecendo agora (o que começou por último, se houver mais de um).
public func eventoEmCurso(_ eventos: [EventoDoCalendario], agora: Date) -> EventoDoCalendario? {
    eventos.filter { $0.inicio <= agora && agora < $0.fim }.max { $0.inicio < $1.inicio }
}

/// O fuso das horas que o Inari mostra.
public let fusoDeSaoPaulo = TimeZone(identifier: "America/Sao_Paulo") ?? .current

/// `14:00 · 4 participantes` (sem participantes, só a hora).
public func linhaDaReuniao(_ evento: EventoDoCalendario, fuso: TimeZone = fusoDeSaoPaulo) -> String {
    let hora = horaCurta(evento.inicio, fuso: fuso)
    let n = evento.participantes.count
    guard n > 0 else { return hora }
    return n == 1
        ? tr("\(hora) · 1 participante", "\(hora) · 1 participant")
        : tr("\(hora) · \(n) participantes", "\(hora) · \(n) participants")
}

/// `Reunião em 10 min` / `Reunião em 1 min`.
public func tituloDoAvisoDeReuniao(_ aviso: AvisoDeReuniao) -> String {
    tr("Reunião em \(aviso.minutos) min", "Meeting in \(aviso.minutos) min")
}
