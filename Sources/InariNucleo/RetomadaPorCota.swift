import Foundation

/// Sessão do app do Claude que parou porque a cota acabou (`StopFailure` `rate_limit`).
public struct ParadaPorCota: Codable, Sendable, Equatable {
    public var sessao: String
    public var sessaoDoApp: String
    public var pasta: String
    public var paradaEm: Date
    /// Hora de renovação lida do texto da mensagem de erro, se veio.
    public var renovaEm: Date?

    public init(sessao: String, sessaoDoApp: String, pasta: String, paradaEm: Date, renovaEm: Date? = nil) {
        self.sessao = sessao
        self.sessaoDoApp = sessaoDoApp
        self.pasta = pasta
        self.paradaEm = paradaEm
        self.renovaEm = renovaEm
    }
}

/// A contagem aberta no cartão: ao fim, o app manda "continue" às `sessoes`.
public struct ContagemDeRetomada: Sendable, Equatable {
    public var sessoes: [ParadaPorCota]
    public var terminaEm: Date

    public init(sessoes: [ParadaPorCota], terminaEm: Date) {
        self.sessoes = sessoes
        self.terminaEm = terminaEm
    }

    public func segundosRestantes(agora: Date) -> Int {
        max(0, Int(ceil(terminaEm.timeIntervalSince(agora))))
    }

    public func texto(agora: Date) -> String {
        let n = sessoes.count
        return "Retomando \(n) \(n == 1 ? "sessão" : "sessões") em \(segundosRestantes(agora: agora)) s"
    }
}

/// Registra as sessões paradas por cota e conduz a contagem de retomada. Pura: o relógio vem de fora (INA-F47).
public struct RetomadaPorCota: Sendable, Equatable {
    public static let duracaoDaContagem: TimeInterval = 30
    public static let margemDaRenovacao: TimeInterval = 60
    public static let validade: TimeInterval = 8 * 86_400

    public private(set) var paradas: [ParadaPorCota]
    public private(set) var contagem: ContagemDeRetomada?

    public init(paradas: [ParadaPorCota] = []) {
        self.paradas = paradas
    }

    /// `true` se `paradas` ou `contagem` mudou.
    public mutating func registrar(_ e: Envelope, agora: Date) -> Bool {
        let evento = e.evento
        if evento.nome == "StopFailure" {
            guard evento.erro == "rate_limit", e.produtoEfetivo == .claude, let app = e.sessaoDoApp else { return false }
            let renova = [evento.ultimaMensagem, evento.detalhesDoErro].compactMap { $0 }
                .lazy.compactMap { horaDaRenovacao($0, depoisDe: agora) }.first
            let parada = ParadaPorCota(
                sessao: evento.sessao, sessaoDoApp: app, pasta: evento.pasta, paradaEm: agora, renovaEm: renova)
            if let i = paradas.firstIndex(where: { $0.sessao == evento.sessao }) {
                paradas[i] = parada
            } else {
                paradas.append(parada)
            }
            return true
        }
        guard ["UserPromptSubmit", "Stop", "SessionEnd"].contains(evento.nome), evento.motivo != "other" else { return false }
        let antes = (paradas, contagem)
        paradas.removeAll { $0.sessao == evento.sessao }
        if var c = contagem {
            c.sessoes.removeAll { $0.sessao == evento.sessao }
            contagem = c.sessoes.isEmpty ? nil : c
        }
        return antes.0 != paradas || antes.1 != contagem
    }

    public mutating func avaliar(cotaDaContaAtiva: Cota?, contaTrocouEm: Date?, agora: Date) -> Bool {
        let antes = (paradas, contagem)
        paradas.removeAll { agora.timeIntervalSince($0.paradaEm) > Self.validade }
        if contagem == nil {
            let prontas = paradas.filter { pronta($0, cota: cotaDaContaAtiva, troca: contaTrocouEm, agora: agora) }
            if !prontas.isEmpty {
                contagem = ContagemDeRetomada(sessoes: prontas, terminaEm: agora.addingTimeInterval(Self.duracaoDaContagem))
            }
        }
        return antes.0 != paradas || antes.1 != contagem
    }

    public mutating func cancelar() {
        guard let c = contagem else { return }
        let ids = Set(c.sessoes.map(\.sessao))
        paradas.removeAll { ids.contains($0.sessao) }
        contagem = nil
    }

    /// Contagem vencida: devolve as sessões para o app mandar a mensagem, e as tira da lista.
    public mutating func concluir(agora: Date) -> [ParadaPorCota]? {
        guard let c = contagem, c.terminaEm <= agora else { return nil }
        let ids = Set(c.sessoes.map(\.sessao))
        paradas.removeAll { ids.contains($0.sessao) }
        contagem = nil
        return c.sessoes
    }

    private func pronta(_ p: ParadaPorCota, cota: Cota?, troca: Date?, agora: Date) -> Bool {
        if let troca, troca > p.paradaEm { return true }
        if let cota, let lida = cota.lidaEm, lida > p.paradaEm, cota.erro == nil,
           let semana = cota.semana, semana.uso < 100, (cota.cincoHoras?.uso ?? 0) < 100 {
            return true
        }
        if let renova = p.renovaEm, renova.addingTimeInterval(Self.margemDaRenovacao) <= agora { return true }
        return false
    }
}

/// Lê `resets 3pm (America/Sao_Paulo)` (também `9:30am`, `Dec 9 at 9am`) e devolve a próxima ocorrência depois de `depoisDe`.
public func horaDaRenovacao(_ texto: String, depoisDe: Date) -> Date? {
    let padrao = #"resets (?:([A-Z][a-z]{2}) (\d{1,2}) at )?(\d{1,2})(?::(\d{2}))?(am|pm) \(([^)]+)\)"#
    guard let regex = try? NSRegularExpression(pattern: padrao),
          let m = regex.firstMatch(in: texto, range: NSRange(texto.startIndex..., in: texto))
    else { return nil }
    func grupo(_ i: Int) -> String? {
        guard let r = Range(m.range(at: i), in: texto) else { return nil }
        return String(texto[r])
    }
    guard let relogio = grupo(3).flatMap(Int.init), (1...12).contains(relogio), let sufixo = grupo(5),
          let nomeDoFuso = grupo(6), let fuso = TimeZone(identifier: nomeDoFuso)
    else { return nil }
    let minuto = grupo(4).flatMap(Int.init) ?? 0
    guard (0...59).contains(minuto) else { return nil }
    let hora = relogio % 12 + (sufixo == "pm" ? 12 : 0)
    var calendario = Calendar(identifier: .gregorian)
    calendario.timeZone = fuso

    if let nomeDoMes = grupo(1), let dia = grupo(2).flatMap(Int.init) {
        let meses = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        guard let indice = meses.firstIndex(of: nomeDoMes) else { return nil }
        let ano = calendario.component(.year, from: depoisDe)
        for a in [ano, ano + 1] {
            let comps = DateComponents(year: a, month: indice + 1, day: dia, hour: hora, minute: minuto)
            if let d = calendario.date(from: comps), d > depoisDe { return d }
        }
        return nil
    }
    let base = calendario.dateComponents([.year, .month, .day], from: depoisDe)
    guard let hoje = calendario.date(
        from: DateComponents(year: base.year, month: base.month, day: base.day, hour: hora, minute: minuto))
    else { return nil }
    if hoje > depoisDe { return hoje }
    return calendario.date(byAdding: .day, value: 1, to: hoje)
}
