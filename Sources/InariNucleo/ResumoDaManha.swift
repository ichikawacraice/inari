import Foundation

/// O cartão "Bom dia": o dia do operador, montado sobre o que os modelos já leram.
/// Cada bloco é `nil` (ou vazio) quando a fonte está desligada ou não tem nada: o cartão não mostra.
public struct ResumoDaManha: Sendable, Equatable {
    public struct Reuniao: Sendable, Equatable {
        public let hora: String
        public let titulo: String
    }

    /// As próximas reuniões de hoje (no máximo 5), hora e título.
    public let reunioes: [Reuniao]
    /// Títulos dos PRs com pedido de revisão para você.
    public let prs: [String]
    /// Sessões do Orca que terminaram desde ontem e perguntas abertas; `nil` com o Orca desligado ou nada a contar.
    public let orca: (terminadas: Int, perguntas: Int)?
    /// Rótulo e título das entregas do kit desde ontem.
    public let entregas: [String]
    /// Uso (0–100) da janela de 5 h e da semana da conta em uso; `nil` sem conta ou sem leitura.
    public let cota: (cincoHoras: Double?, semana: Double?)?

    public var vazio: Bool { reunioes.isEmpty && prs.isEmpty && orca == nil && entregas.isEmpty && cota == nil }

    public static func == (a: ResumoDaManha, b: ResumoDaManha) -> Bool {
        a.reunioes == b.reunioes && a.prs == b.prs && a.entregas == b.entregas
            && a.orca?.terminadas == b.orca?.terminadas && a.orca?.perguntas == b.orca?.perguntas
            && a.cota?.cincoHoras == b.cota?.cincoHoras && a.cota?.semana == b.cota?.semana
    }
}

private func calendarioDeSaoPaulo() -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = fusoDeSaoPaulo
    return c
}

/// `2026-12-15`: o dia em São Paulo, para gravar quando o resumo foi mostrado.
public func diaDoResumo(_ agora: Date) -> String {
    let d = calendarioDeSaoPaulo().dateComponents([.year, .month, .day], from: agora)
    return String(format: "%04d-%02d-%02d", d.year ?? 0, d.month ?? 0, d.day ?? 0)
}

/// Mostra uma vez por dia (São Paulo), a partir da hora mínima.
public func deveMostrarResumo(agora: Date, ultimoDia: String?, horaMinima: Int, ligado: Bool) -> Bool {
    guard ligado, ultimoDia != diaDoResumo(agora) else { return false }
    return calendarioDeSaoPaulo().component(.hour, from: agora) >= horaMinima
}

/// Monta o resumo. Fonte desligada entra como `nil`; "desde ontem" é desde a meia-noite de ontem em São Paulo.
public func montarResumoDaManha(
    agora: Date,
    reunioes: [EventoDoCalendario]?,
    github: [AvisoDoGitHub]?,
    agentesDoOrca: [AgenteDoOrca]?,
    perguntasDoOrca: Int,
    entregues: [ItemDoKit]?,
    conta: LinhaDeConta?
) -> ResumoDaManha {
    let c = calendarioDeSaoPaulo()
    let ontem = c.date(byAdding: .day, value: -1, to: c.startOfDay(for: agora)) ?? agora
    let proximas = (reunioes ?? []).filter { $0.fim > agora }.sorted { $0.inicio < $1.inicio }.prefix(5)
    let orca = agentesDoOrca.flatMap { agentes -> (Int, Int)? in
        let terminadas = agentes.filter { $0.state == "done" && $0.atualizadoEm >= ontem }.count
        return terminadas == 0 && perguntasDoOrca == 0 ? nil : (terminadas, perguntasDoOrca)
    }
    let entregas = (entregues ?? []).filter { ($0.entrega?.em ?? .distantPast) >= ontem }
    let cota = conta.flatMap { c -> (Double?, Double?)? in
        c.usoCincoHoras == nil && c.usoSemana == nil ? nil : (c.usoCincoHoras, c.usoSemana)
    }
    return ResumoDaManha(
        reunioes: proximas.map { .init(hora: horaCurta($0.inicio, fuso: fusoDeSaoPaulo), titulo: $0.titulo) },
        prs: (github ?? []).filter { $0.motivo == .pedidoDeRevisao }.map(\.titulo),
        orca: orca.map { (terminadas: $0.0, perguntas: $0.1) },
        entregas: entregas.map { "\($0.rotulo) \($0.titulo)" },
        cota: cota.map { (cincoHoras: $0.0, semana: $0.1) })
}

// Títulos dos blocos com o número já no singular ou no plural.

/// `1 reunião hoje` / `3 reuniões hoje`.
public func tituloDasReunioesDoResumo(_ n: Int) -> String {
    n == 1 ? tr("1 reunião hoje", "1 meeting today") : tr("\(n) reuniões hoje", "\(n) meetings today")
}

/// `1 PR esperando você` / `2 PRs esperando você`.
public func tituloDosPRsDoResumo(_ n: Int) -> String {
    n == 1 ? tr("1 PR esperando você", "1 PR waiting on you") : tr("\(n) PRs esperando você", "\(n) PRs waiting on you")
}

/// `1 entrega desde ontem` / `2 entregas desde ontem`.
public func tituloDasEntregasDoResumo(_ n: Int) -> String {
    n == 1 ? tr("1 entrega desde ontem", "1 delivery since yesterday")
        : tr("\(n) entregas desde ontem", "\(n) deliveries since yesterday")
}

/// `1 sessão terminou · 2 perguntas abertas`.
public func linhaDoOrcaNoResumo(terminadas: Int, perguntas: Int) -> String {
    let sessoes = terminadas == 1
        ? tr("1 sessão terminou", "1 session finished")
        : tr("\(terminadas) sessões terminaram", "\(terminadas) sessions finished")
    let abertas = perguntas == 1
        ? tr("1 pergunta aberta", "1 open question")
        : tr("\(perguntas) perguntas abertas", "\(perguntas) open questions")
    return "\(sessoes) · \(abertas)"
}
