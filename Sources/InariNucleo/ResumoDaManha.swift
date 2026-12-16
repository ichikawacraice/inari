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
