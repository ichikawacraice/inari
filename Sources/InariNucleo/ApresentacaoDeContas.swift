import Foundation

public struct LinhaDeConta: Sendable, Equatable, Identifiable {
    public var id: String
    public var nome: String
    public var ativa: Bool
    /// `salva && !ativa`.
    public var podeTrocar: Bool
    public var cincoHoras: String
    public var semana: String
    public var leitura: String
    public var semLeitura: Bool
    /// 0–100; `nil` sem leitura ou sem a janela.
    public var usoCincoHoras: Double? = nil
    public var usoSemana: Double? = nil
    /// `23:40` hoje, `sáb 01:00` outro dia.
    public var renovaCincoHoras: String? = nil
    /// Só o dia: `seg`; `hoje` se renova hoje.
    public var renovaSemana: String? = nil
    /// `usoCincoHoras >= limiarVermelho`.
    public var cincoHorasNoLimite: Bool = false

    public static let limiarVermelho = 85.0
}

private let diasDaSemana = ["dom", "seg", "ter", "qua", "qui", "sex", "sáb"]

private func calendario(_ fuso: TimeZone) -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = fuso
    return c
}

private func doisDigitos(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }

private func horaMinuto(_ d: Date, _ cal: Calendar) -> String {
    let c = cal.dateComponents([.hour, .minute], from: d)
    return "\(doisDigitos(c.hour ?? 0)):\(doisDigitos(c.minute ?? 0))"
}

/// `15:30` se for hoje; `sáb 01:00` nos outros dias.
private func renovacao(_ d: Date, agora: Date, fuso: TimeZone) -> String {
    let cal = calendario(fuso)
    if cal.isDate(d, inSameDayAs: agora) { return horaMinuto(d, cal) }
    let dia = diasDaSemana[(cal.component(.weekday, from: d) - 1) % 7]
    return "\(dia) \(horaMinuto(d, cal))"
}

/// `hoje` se for hoje; senão só o dia abreviado (`seg`).
private func diaDaRenovacao(_ d: Date, agora: Date, fuso: TimeZone) -> String {
    let cal = calendario(fuso)
    if cal.isDate(d, inSameDayAs: agora) { return "hoje" }
    return diasDaSemana[(cal.component(.weekday, from: d) - 1) % 7]
}

private func textoDaJanela(_ rotulo: String, _ janela: Janela?, agora: Date, fuso: TimeZone) -> String {
    guard let janela else { return "\(rotulo) —" }
    var texto = "\(rotulo) \(Int(janela.uso.rounded()))%"
    if let r = janela.renovaEm { texto += " · renova \(renovacao(r, agora: agora, fuso: fuso))" }
    return texto
}

private func idade(_ desde: Date, agora: Date) -> String {
    let s = max(0, agora.timeIntervalSince(desde))
    if s < 60 { return "agora" }
    if s < 3600 { return "há \(Int(s / 60)) min" }
    if s < 86400 { return "há \(Int(s / 3600)) h" }
    return "há \(Int(s / 86400)) d"
}

private func leituraDe(_ cota: Cota?, agora: Date, fuso: TimeZone) -> (texto: String, semLeitura: Bool) {
    guard let cota, cota.erro != nil || cota.lidaEm != nil else {
        return ("Sem leitura · nunca lida", true)
    }
    if cota.erro == nil, let lida = cota.lidaEm {
        let cal = calendario(fuso)
        if cal.isDate(lida, inSameDayAs: agora) { return ("lida às \(horaMinuto(lida, cal))", false) }
        let c = cal.dateComponents([.day, .month], from: lida)
        return ("lida em \(doisDigitos(c.day ?? 0))/\(doisDigitos(c.month ?? 0)) \(horaMinuto(lida, cal))", false)
    }
    var texto = "Sem leitura · "
    if let lida = cota.lidaEm { texto += "última \(idade(lida, agora: agora))" } else { texto += "nunca lida" }
    switch cota.erro {
    case .venceu: texto += " (login vencido)"
    case .limite:
        if let t = cota.tentarDepois {
            texto += " (limite da API, tenta às \(horaMinuto(t, calendario(fuso))))"
        } else {
            texto += " (limite da API)"
        }
    case .rede: texto += " (sem rede)"
    case .formato: texto += " (resposta desconhecida)"
    case nil: break
    }
    return (texto, true)
}

public func linhasDeConta(
    _ contas: [ContaGuardada], cotas: [String: Cota], agora: Date, fuso: TimeZone = .current
) -> [LinhaDeConta] {
    func prefixo(_ c: ContaGuardada) -> String { String(c.id.prefix(8)) }
    func nome(_ c: ContaGuardada) -> String {
        if c.nome != prefixo(c) { return c.nome }
        if let email = cotas[c.id]?.email { return email }
        return prefixo(c)
    }
    /// 0 = ativa; 1 = semana com data futura; 2 = o resto.
    func grupo(_ c: ContaGuardada) -> (Int, Date) {
        if c.ativa { return (0, .distantPast) }
        if let r = cotas[c.id]?.semana?.renovaEm, r > agora { return (1, r) }
        return (2, .distantPast)
    }
    let ordenadas = contas.map { ($0, nome($0), grupo($0)) }.sorted { a, b in
        if a.2.0 != b.2.0 { return a.2.0 < b.2.0 }
        if a.2.1 != b.2.1 { return a.2.1 < b.2.1 }
        return a.1.localizedStandardCompare(b.1) == .orderedAscending
    }
    return ordenadas.map { conta, nome, _ in
        let cota = cotas[conta.id]
        let leitura = leituraDe(cota, agora: agora, fuso: fuso)
        let lida = cota?.erro == nil ? cota : nil
        let cinco = lida?.cincoHoras
        let sem = lida?.semana
        return LinhaDeConta(
            id: conta.id, nome: nome, ativa: conta.ativa,
            podeTrocar: conta.salva && !conta.ativa,
            cincoHoras: cota == nil ? "5 h ?" : textoDaJanela("5 h", cota?.cincoHoras, agora: agora, fuso: fuso),
            semana: cota == nil ? "Semana ?" : textoDaJanela("Semana", cota?.semana, agora: agora, fuso: fuso),
            leitura: leitura.texto, semLeitura: leitura.semLeitura,
            usoCincoHoras: cinco?.uso, usoSemana: sem?.uso,
            renovaCincoHoras: cinco?.renovaEm.map { renovacao($0, agora: agora, fuso: fuso) },
            renovaSemana: sem?.renovaEm.map { diaDaRenovacao($0, agora: agora, fuso: fuso) },
            cincoHorasNoLimite: (cinco?.uso ?? 0) >= LinhaDeConta.limiarVermelho)
    }
}

/// O que a pílula fechada mostra da conta em uso.
public struct CotaDaBarra: Sendable, Equatable {
    /// 0–100 da janela de 5 h; `nil` = anel cinza vazio.
    public var uso: Double?
    public var noLimite: Bool
    /// `62%`; `nil` sem leitura.
    public var texto: String?
    public var dica: String
}

/// `nil` sem conta nenhuma; conta ativa sem leitura → `uso` nil; nenhuma ativa → `uso` nil.
public func cotaDaBarra(_ linhas: [LinhaDeConta]) -> CotaDaBarra? {
    guard !linhas.isEmpty else { return nil }
    guard let ativa = linhas.first(where: \.ativa) else {
        return CotaDaBarra(uso: nil, noLimite: false, texto: nil, dica: "Nenhuma conta em uso")
    }
    guard let uso = ativa.usoCincoHoras else {
        return CotaDaBarra(uso: nil, noLimite: false, texto: nil, dica: "\(ativa.nome)\nSem leitura ainda")
    }
    return CotaDaBarra(
        uso: uso, noLimite: ativa.cincoHorasNoLimite, texto: "\(Int(uso.rounded()))%",
        dica: "\(ativa.nome)\n\(ativa.cincoHoras)\n\(ativa.semana)")
}

public struct AvisoDeCota: Sendable, Equatable {
    public var conta: String
    /// `"5 h"` ou `"semana"`.
    public var janela: String
    public var uso: Double
    public var renovaEm: Date?

    public init(conta: String, janela: String, uso: Double, renovaEm: Date?) {
        self.conta = conta
        self.janela = janela
        self.uso = uso
        self.renovaEm = renovaEm
    }
}

/// Avisa uma vez por (conta, janela, `renovaEm`) quando o uso chega ao limiar.
public struct VigiaDeCotas: Sendable {
    public static let limiar = 90.0

    private struct Chave: Hashable {
        var conta: String
        var janela: String
        var renovaEm: Date?
    }

    private var avisadas: Set<Chave> = []

    public init() {}

    public mutating func avaliar(conta: String, cota: Cota?) -> AvisoDeCota? {
        guard let cota, cota.erro == nil else { return nil }
        let candidatas: [(String, Janela?)] = [("5 h", cota.cincoHoras), ("semana", cota.semana)]
        var primeiro: AvisoDeCota?
        for (nome, janela) in candidatas {
            guard let janela, janela.uso >= Self.limiar else { continue }
            let chave = Chave(conta: conta, janela: nome, renovaEm: janela.renovaEm)
            guard avisadas.insert(chave).inserted else { continue }
            if primeiro == nil {
                primeiro = AvisoDeCota(conta: conta, janela: nome, uso: janela.uso, renovaEm: janela.renovaEm)
            }
        }
        return primeiro
    }
}

public func textoDoAviso(_ a: AvisoDeCota, nome: String, agora: Date, fuso: TimeZone = .current) -> String {
    var texto = "Cota de \(a.janela) da conta \(nome) em \(Int(a.uso.rounded()))%"
    if let r = a.renovaEm { texto += " · renova \(renovacao(r, agora: agora, fuso: fuso))" }
    return texto
}

public struct ConfirmacaoDeTroca: Sendable, Equatable {
    /// Nome da conta de destino.
    public var destino: String
    /// Títulos das conversas no meio de um turno.
    public var conversasEmTurno: [String]
    public var abertaEm: Date

    public init(destino: String, conversasEmTurno: [String], abertaEm: Date) {
        self.destino = destino
        self.conversasEmTurno = conversasEmTurno
        self.abertaEm = abertaEm
    }

    public func aceitaConfirmar(agora: Date) -> Bool {
        agora.timeIntervalSince(abertaEm) >= 0.5
    }

    public var texto: String {
        let base = "O app do Claude vai fechar e abrir de novo na conta \(destino)."
        let n = conversasEmTurno.count
        if n == 0 { return base + " Nenhuma conversa está no meio de um turno." }
        let titulos = conversasEmTurno.joined(separator: ", ")
        if n == 1 { return base + " 1 conversa no meio de um turno será retomada: \(titulos)." }
        return base + " \(n) conversas no meio de um turno serão retomadas: \(titulos)."
    }
}

/// O que a aba Contas diz quando a troca termina bem.
public func textoDoFimDaTroca(_ resultado: ResultadoDaTroca, nome: String) -> String {
    if resultado.jaAtiva { return "Essa conta já está ativa." }
    var texto = "Agora na conta \(nome)."
    let n = resultado.cortadas.count
    if n == 1 { texto += " 1 conversa retomada." } else if n > 1 { texto += " \(n) conversas retomadas." }
    return texto
}
