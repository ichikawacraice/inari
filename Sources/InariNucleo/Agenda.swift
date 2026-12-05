import Foundation

/// Para onde vai o pedido agendado: uma sessão que já existe no app do Claude ou uma sessão nova numa pasta.
public enum DestinoDoPedido: Codable, Sendable, Equatable {
    case sessao(sessaoDoApp: String, titulo: String)
    case novaSessao(pasta: String)

    /// `titulo` da sessão, ou "sessão nova em <última pasta>".
    public var nome: String {
        switch self {
        case .sessao(_, let titulo):
            return titulo
        case .novaSessao(let pasta):
            return "sessão nova em \(URL(fileURLWithPath: pasta).lastPathComponent)"
        }
    }
}

/// Quando o pedido sai: numa hora escolhida ou na hora fixa em que a cota renova (calculada ao agendar).
public enum QuandoDoPedido: Codable, Sendable, Equatable {
    case hora(Date)
    case cotaRenovar(Date)

    public var alvo: Date {
        switch self {
        case .hora(let d), .cotaRenovar(let d): return d
        }
    }
}

public struct PedidoAgendado: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var texto: String
    public var destino: DestinoDoPedido
    public var quando: QuandoDoPedido
    public var criadoEm: Date
    public var tentativas: Int
    public var proximaTentativa: Date?

    public init(
        id: UUID = UUID(), texto: String, destino: DestinoDoPedido, quando: QuandoDoPedido, criadoEm: Date,
        tentativas: Int = 0, proximaTentativa: Date? = nil
    ) {
        self.id = id
        self.texto = texto
        self.destino = destino
        self.quando = quando
        self.criadoEm = criadoEm
        self.tentativas = tentativas
        self.proximaTentativa = proximaTentativa
    }

    private enum CodingKeys: String, CodingKey {
        case id, texto, destino, quando, criadoEm, tentativas, proximaTentativa
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        texto = try c.decode(String.self, forKey: .texto)
        destino = try c.decode(DestinoDoPedido.self, forKey: .destino)
        quando = try c.decode(QuandoDoPedido.self, forKey: .quando)
        criadoEm = try c.decode(Date.self, forKey: .criadoEm)
        tentativas = try c.decodeIfPresent(Int.self, forKey: .tentativas) ?? 0
        proximaTentativa = try c.decodeIfPresent(Date.self, forKey: .proximaTentativa)
    }
}

/// Um pedido que chegou na hora. `perdido`: passou de `Agenda.validadeDoAtraso`, não deve ser enviado.
public struct Vencimento: Sendable, Equatable {
    public var pedido: PedidoAgendado
    public var atraso: TimeInterval
    public var perdido: Bool

    public init(pedido: PedidoAgendado, atraso: TimeInterval, perdido: Bool) {
        self.pedido = pedido
        self.atraso = atraso
        self.perdido = perdido
    }
}

public enum RecusaDoAgendamento: Error, Equatable {
    case textoVazio, textoLongo, horaPassada, destinoInvalido
}

/// A lista de pedidos agendados, sempre ordenada pela hora de saída.
public struct Agenda: Sendable, Equatable {
    public static let atrasoTolerado: TimeInterval = 120
    public static let validadeDoAtraso: TimeInterval = 12 * 3600
    public static let margemDaCota: TimeInterval = 60
    public static let maxTentativas = 5
    public static let intervaloEntreTentativas: TimeInterval = 60
    public static let limiteDeTexto = 20_000

    public private(set) var pedidos: [PedidoAgendado]

    public init(pedidos: [PedidoAgendado] = []) {
        self.pedidos = pedidos.sorted { $0.quando.alvo < $1.quando.alvo }
    }

    private mutating func inserir(_ p: PedidoAgendado) {
        pedidos.append(p)
        pedidos.sort { $0.quando.alvo < $1.quando.alvo }
    }

    public mutating func agendar(_ p: PedidoAgendado, agora: Date) throws(RecusaDoAgendamento) {
        if p.texto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { throw .textoVazio }
        if p.texto.count > Agenda.limiteDeTexto { throw .textoLongo }
        if p.quando.alvo <= agora { throw .horaPassada }
        switch p.destino {
        case .sessao(let id, _):
            if linkSeguroDaSessao(id) == nil { throw .destinoInvalido }
        case .novaSessao(let pasta):
            if !pasta.hasPrefix("/") { throw .destinoInvalido }
        }
        inserir(p)
    }

    @discardableResult
    public mutating func cancelar(_ id: UUID) -> Bool {
        guard let i = pedidos.firstIndex(where: { $0.id == id }) else { return false }
        pedidos.remove(at: i)
        return true
    }

    /// Tira da lista e devolve os pedidos na hora (e fora da espera de nova tentativa).
    public mutating func vencidos(agora: Date) -> [Vencimento] {
        let prontos = pedidos.filter { p in
            p.quando.alvo <= agora && (p.proximaTentativa.map { $0 <= agora } ?? true)
        }
        guard !prontos.isEmpty else { return [] }
        let ids = Set(prontos.map(\.id))
        pedidos.removeAll { ids.contains($0.id) }
        return prontos.map { p in
            let atraso = agora.timeIntervalSince(p.quando.alvo)
            return Vencimento(pedido: p, atraso: atraso, perdido: atraso > Agenda.validadeDoAtraso)
        }
    }

    /// Devolve à lista um pedido que não saiu. `false` = desistiu (esgotou as tentativas) e não volta.
    public mutating func devolver(_ p: PedidoAgendado, agora: Date) -> Bool {
        var novo = p
        novo.tentativas += 1
        if novo.tentativas >= Agenda.maxTentativas { return false }
        novo.proximaTentativa = agora.addingTimeInterval(Agenda.intervaloEntreTentativas)
        inserir(novo)
        return true
    }

    public static func decodificar(_ dados: Data) -> Agenda? {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return (try? d.decode(Formato.self, from: dados)).map { Agenda(pedidos: $0.pedidos) }
    }

    public func codificar() -> Data {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.sortedKeys]
        return (try? e.encode(Formato(pedidos: pedidos))) ?? Data("{\"pedidos\":[]}".utf8)
    }

    private struct Formato: Codable {
        var pedidos: [PedidoAgendado]
    }
}

/// A hora em que a cota renova, mais `Agenda.margemDaCota`; `nil` se não há renovação futura conhecida.
/// Janelas esgotadas (uso >= 100): a que renova mais tarde. Nenhuma esgotada: a de 5 h, senão a da semana.
public func alvoDaCotaRenovar(cincoHoras: Janela?, semana: Janela?, agora: Date) -> Date? {
    let futuras = [cincoHoras, semana].compactMap { $0 }.filter { ($0.renovaEm ?? .distantPast) > agora }
    let base: Date?
    if let tardia = futuras.filter({ $0.uso >= 100 }).compactMap(\.renovaEm).max() {
        base = tardia
    } else if let c = cincoHoras?.renovaEm, c > agora {
        base = c
    } else if let s = semana?.renovaEm, s > agora {
        base = s
    } else {
        base = nil
    }
    return base?.addingTimeInterval(Agenda.margemDaCota)
}

private func duracaoCurta(_ segundos: TimeInterval) -> String {
    let total = Int(max(0, segundos))
    if total < 3600 { return "\(total / 60) min" }
    let horas = total / 3600
    let minutos = (total % 3600) / 60
    return minutos == 0 ? "\(horas) h" : "\(horas) h \(minutos) min"
}

private func horaDoPedido(_ alvo: Date, agora: Date, fuso: TimeZone) -> String {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = fuso
    let c = cal.dateComponents([.hour, .minute, .weekday], from: alvo)
    let hhmm = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    if cal.isDate(alvo, inSameDayAs: agora) { return hhmm }
    let dias = ["dom", "seg", "ter", "qua", "qui", "sex", "sáb"]
    return "\(dias[((c.weekday ?? 1) - 1) % 7]) \(hhmm)"
}

/// O texto do cartão de resultado. `resultado == nil`: o pedido passou da validade e não foi enviado.
public func textoDoVencimento(_ v: Vencimento, resultado: ResultadoDoEnvio?, agora: Date, fuso: TimeZone) -> String {
    let nome = v.pedido.destino.nome
    guard let resultado else {
        let hora = horaDoPedido(v.pedido.quando.alvo, agora: agora, fuso: fuso)
        return "Pedido para \(nome) das \(hora) não foi enviado: passou da hora há mais de 12 h."
    }
    switch resultado {
    case .enviou:
        if v.atraso <= Agenda.atrasoTolerado { return "Pedido agendado enviado a \(nome)." }
        let atraso = "Pedido agendado enviado a \(nome), com \(duracaoCurta(v.atraso)) de atraso"
        // Com retentativa, o atraso veio do operador ocupado, não do sono.
        return v.pedido.tentativas > 0 ? atraso + "." : atraso + " (o Mac dormia ou o Inari estava fechado)."
    case .semPermissao:
        return "Sem permissão de Acessibilidade: o pedido para \(nome) não foi enviado."
    case .naoAchou:
        return "Não consegui enviar o pedido para \(nome) (não achei a tela)."
    case .rascunho:
        return "Não consegui enviar o pedido para \(nome) (havia rascunho no campo)."
    case .ocupado:
        return "Não consegui enviar o pedido para \(nome) (você estava digitando)."
    case .sessaoInvalida:
        return "Não consegui enviar o pedido para \(nome) (sessão inválida)."
    }
}
