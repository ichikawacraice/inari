import Foundation

/// Os dois lembretes da ilha: beber água e levantar para alongar.
public enum TipoDeLembrete: String, Sendable, CaseIterable, Codable {
    case agua, alongar

    public var titulo: String {
        switch self {
        case .agua: tr("Hora da água", "Time for water")
        case .alongar: tr("Hora de levantar e alongar", "Time to stand up and stretch")
        }
    }

    public func resumo(minutos: Int) -> String {
        switch self {
        case .agua: tr("faz \(minutos) min desde o último copo", "\(minutos) min since your last glass")
        case .alongar: tr("faz \(minutos) min sentado", "\(minutos) min sitting")
        }
    }

    public var confirmar: String {
        switch self {
        case .agua: tr("Bebi", "Drank")
        case .alongar: tr("Alonguei", "Stretched")
        }
    }
}

/// Configuração gravada (vai dentro de `AjustesDoInari`). Cada chave decodifica com `decodeIfPresent` e cai no padrão.
public struct ConfigDeLembretes: Codable, Sendable, Equatable {
    public var agua = true, alongar = true
    public var minutosAgua = 60, minutosAlongar = 50
    public var inicio = 9, fim = 19  // horas cheias; fim exclusivo; 24 = meia-noite
    public var dias: Set<Int> = [2, 3, 4, 5, 6]  // `Calendar.weekday`: 1 = dom … 7 = sáb
    public static let minutosValidos = 15...180

    public init() {}

    private enum CodingKeys: String, CodingKey {
        case agua, alongar, minutosAgua, minutosAlongar, inicio, fim, dias
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let p = ConfigDeLembretes()
        agua = try c.decodeIfPresent(Bool.self, forKey: .agua) ?? p.agua
        alongar = try c.decodeIfPresent(Bool.self, forKey: .alongar) ?? p.alongar
        minutosAgua = try c.decodeIfPresent(Int.self, forKey: .minutosAgua) ?? p.minutosAgua
        minutosAlongar = try c.decodeIfPresent(Int.self, forKey: .minutosAlongar) ?? p.minutosAlongar
        inicio = try c.decodeIfPresent(Int.self, forKey: .inicio) ?? p.inicio
        fim = try c.decodeIfPresent(Int.self, forKey: .fim) ?? p.fim
        dias = try c.decodeIfPresent(Set<Int>.self, forKey: .dias) ?? p.dias
    }

    /// Intervalos presos em 15–180; horas presas em 0–23 (início) e 1–24 (fim); `fim <= inicio` → `fim = min(inicio + 1, 24)`.
    public func normalizada() -> ConfigDeLembretes {
        var n = self
        n.minutosAgua = min(max(minutosAgua, Self.minutosValidos.lowerBound), Self.minutosValidos.upperBound)
        n.minutosAlongar = min(max(minutosAlongar, Self.minutosValidos.lowerBound), Self.minutosValidos.upperBound)
        n.inicio = min(max(inicio, 0), 23)
        n.fim = min(max(fim, 1), 24)
        if n.fim <= n.inicio { n.fim = min(n.inicio + 1, 24) }
        n.dias = dias.filter { (1...7).contains($0) }
        return n
    }

    public var ligados: Set<TipoDeLembrete> {
        var s: Set<TipoDeLembrete> = []
        if agua { s.insert(.agua) }
        if alongar { s.insert(.alongar) }
        return s
    }

    public func minutos(_ t: TipoDeLembrete) -> Int {
        switch t {
        case .agua: minutosAgua
        case .alongar: minutosAlongar
        }
    }

    /// "Só entre 09:00 e 19:00, seg a sex"; dias corridos viram "seg a sex"; soltos "seg, qua e sex"; os sete "todos os dias"; nenhum "nenhum dia".
    public var resumoDoHorario: String {
        let hora = tr(String(format: "Só entre %02d:00 e %02d:00, ", inicio, fim), String(format: "Only between %02d:00 and %02d:00, ", inicio, fim))
        // Semana começando na segunda: weekday 2…7 e depois 1.
        let ordem = [2, 3, 4, 5, 6, 7, 1]
        let abreviados = diasDaSemana()
        let nomes = Dictionary(uniqueKeysWithValues: abreviados.enumerated().map { ($0.offset + 1, $0.element) })
        let marcados = ordem.filter { dias.contains($0) }
        if marcados.isEmpty { return hora + tr("nenhum dia", "no days") }
        if marcados.count == 7 { return hora + tr("todos os dias", "every day") }
        let posicoes = marcados.map { ordem.firstIndex(of: $0)! }
        let corridos = posicoes.last! - posicoes.first! == marcados.count - 1
        if corridos && marcados.count >= 3 {
            return hora + tr("\(nomes[marcados.first!]!) a \(nomes[marcados.last!]!)", "\(nomes[marcados.first!]!) to \(nomes[marcados.last!]!)")
        }
        let lista = marcados.map { nomes[$0]! }
        if lista.count == 1 { return hora + lista[0] }
        return hora + lista.dropLast().joined(separator: ", ") + tr(" e ", " and ") + lista.last!
    }
}

/// Quando cada lembrete vence. O tempo entra sempre como parâmetro (`agora`).
public struct AgendaDeLembretes: Sendable {
    public static let adiamento: TimeInterval = 600

    private struct Estado: Sendable {
        var base: Date
        var proximo: Date?
        var naTela = false
        /// Adiamento pedido pelo operador: `mudar` não o apaga; `confirmar` sim.
        var adiadoAte: Date?
    }

    private var config: ConfigDeLembretes
    private var calendario: Calendar
    private let segundos: TimeInterval?
    private var estados: [TipoDeLembrete: Estado] = [:]

    /// `segundos`: só para a prova manual (INARI_LEMBRETE_SEGUNDOS) — substitui os dois intervalos e ignora horário e dias.
    public init(agora: Date, config: ConfigDeLembretes, fuso: TimeZone = .current, segundos: TimeInterval? = nil) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = fuso
        self.calendario = cal
        self.config = config.normalizada()
        self.segundos = segundos
        for tipo in TipoDeLembrete.allCases {
            estados[tipo] = Estado(base: agora, proximo: agendar(tipo, desde: agora))
        }
    }

    /// Nova configuração: refaz o `proximo` de cada tipo a partir da última confirmação (ou do `init`), sem disparar o que já está na tela.
    public mutating func mudar(_ config: ConfigDeLembretes) {
        self.config = config.normalizada()
        for tipo in TipoDeLembrete.allCases {
            guard var e = estados[tipo] else { continue }
            if !e.naTela, e.adiadoAte == nil { e.proximo = agendar(tipo, desde: e.base) }
            estados[tipo] = e
        }
    }

    /// Quando o `tipo` vence a seguir (sempre dentro do horário); `nil` se nenhum dia marcado.
    public func proximo(_ tipo: TipoDeLembrete) -> Date? { estados[tipo]?.proximo }

    /// Tipos ligados vencidos em `agora`, na ordem do vencimento, cada um uma vez; ficam "na tela" até `confirmar` ou `adiar`.
    public mutating func vencidos(agora: Date) -> [TipoDeLembrete] {
        let vencidos = TipoDeLembrete.allCases.compactMap { tipo -> (TipoDeLembrete, Date)? in
            guard config.ligados.contains(tipo), let e = estados[tipo], !e.naTela,
                let p = e.proximo, p <= agora
            else { return nil }
            return (tipo, p)
        }
        // `sorted` não garante estabilidade: o desempate pela ordem de `allCases` é explícito.
        let ordem = vencidos.sorted { a, b in
            a.1 != b.1 ? a.1 < b.1 : TipoDeLembrete.allCases.firstIndex(of: a.0)! < TipoDeLembrete.allCases.firstIndex(of: b.0)!
        }
        for (tipo, _) in ordem {
            estados[tipo]?.naTela = true
            estados[tipo]?.adiadoAte = nil
        }
        return ordem.map(\.0)
    }

    /// Próximo = agora + intervalo, ajustado ao horário.
    public mutating func confirmar(_ tipo: TipoDeLembrete, agora: Date) {
        estados[tipo] = Estado(base: agora, proximo: agendar(tipo, desde: agora))
    }

    /// Próximo = agora + 600 s (mesmo fora do horário).
    public mutating func adiar(_ tipo: TipoDeLembrete, agora: Date) {
        guard var e = estados[tipo] else { return }
        e.proximo = agora.addingTimeInterval(Self.adiamento)
        e.adiadoAte = e.proximo
        e.naTela = false
        estados[tipo] = e
    }

    /// Menor `proximo` entre os ligados que não estão na tela; nil se nenhum.
    public func proximoDespertar() -> Date? {
        config.ligados.compactMap { tipo -> Date? in
            guard let e = estados[tipo], !e.naTela else { return nil }
            return e.proximo
        }.min()
    }

    // MARK: - Horário

    private func agendar(_ tipo: TipoDeLembrete, desde base: Date) -> Date? {
        if let segundos { return base.addingTimeInterval(segundos) }
        let intervalo = TimeInterval(config.minutos(tipo) * 60)
        return ajustar(base.addingTimeInterval(intervalo), intervalo: intervalo)
    }

    /// Dentro do horário vale o candidato; fora, vale o próximo início + intervalo.
    private func ajustar(_ c: Date, intervalo: TimeInterval) -> Date? {
        guard !config.dias.isEmpty else { return nil }
        if dentro(c) { return c }
        guard let inicio = proximoInicio(depoisDe: c) else { return nil }
        let candidato = inicio.addingTimeInterval(intervalo)
        // Intervalo maior que a janela: segura no último minuto dela, para nunca vencer fora do horário.
        if dentro(candidato) { return candidato }
        let fimDoDia = instante(hora: config.fim, noDiaDe: inicio)
        return fimDoDia.addingTimeInterval(-60)
    }

    private func instante(hora: Int, noDiaDe d: Date) -> Date {
        let dia = calendario.startOfDay(for: d)
        return calendario.date(byAdding: .hour, value: hora, to: dia)!
    }

    private func dentro(_ d: Date) -> Bool {
        guard config.dias.contains(calendario.component(.weekday, from: d)) else { return false }
        return d >= instante(hora: config.inicio, noDiaDe: d) && d < instante(hora: config.fim, noDiaDe: d)
    }

    /// Primeiro `inicio`:00 de dia marcado estritamente depois de `c`.
    private func proximoInicio(depoisDe c: Date) -> Date? {
        var dia = calendario.startOfDay(for: c)
        for _ in 0...7 {
            if config.dias.contains(calendario.component(.weekday, from: dia)) {
                let i = instante(hora: config.inicio, noDiaDe: dia)
                if i > c { return i }
            }
            dia = calendario.date(byAdding: .day, value: 1, to: dia)!
        }
        return nil
    }
}
