import Foundation

/// Para onde vai o pedido agendado: uma sessão que já existe no app do Claude ou uma sessão nova numa pasta.
public enum DestinoDoPedido: Codable, Sendable, Equatable {
    case sessao(sessaoDoApp: String, titulo: String)
    case novaSessao(pasta: String)
    /// Chat do Orca, pelo `orcaSessionId` (`orca agent send`).
    case orca(sessao: String, titulo: String)
    /// Agente novo num workspace do Orca (`orca agent launch`); `worktree` é o `worktreeId` (`<repo-id>::<pasta>`).
    case novaNoOrca(worktree: String, nome: String, agente: String)

    /// `titulo` da sessão, ou "sessão nova em <última pasta>".
    public var nome: String {
        switch self {
        case .sessao(_, let titulo):
            return titulo
        case .novaSessao(let pasta):
            let ultima = URL(fileURLWithPath: pasta).lastPathComponent
            return tr("sessão nova em \(ultima)", "new session in \(ultima)")
        case .orca(_, let titulo):
            return titulo
        case .novaNoOrca(_, let nome, _):
            return tr("sessão nova em \(nome) (Orca)", "new session in \(nome) (Orca)")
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
    /// Não deu para gravar o pedido no disco.
    case semDisco
}

/// Um resultado de pedido agendado, no cartão de "Precisa de você" até o operador clicar "Ok".
public struct AvisoDaAgenda: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var texto: String
    public var enviado: Bool

    public init(id: UUID = UUID(), texto: String, enviado: Bool) {
        self.id = id
        self.texto = texto
        self.enviado = enviado
    }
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
    /// Resultados que o operador ainda não dispensou (vão ao disco).
    public private(set) var avisos: [AvisoDaAgenda]
    /// Pedidos que saíram da lista e ainda não tiveram resultado: se o Inari fechar no meio, não se sabe se saíram.
    public private(set) var emEnvio: [PedidoAgendado]
    /// Lembretes rápidos, ordenados pela hora; os vencidos ficam com `naTela` até "Feito".
    public private(set) var lembretes: [LembreteRapido]

    public init(
        pedidos: [PedidoAgendado] = [], avisos: [AvisoDaAgenda] = [], emEnvio: [PedidoAgendado] = [],
        lembretes: [LembreteRapido] = []
    ) {
        self.pedidos = pedidos.sorted { $0.quando.alvo < $1.quando.alvo }
        self.avisos = avisos
        self.emEnvio = emEnvio
        self.lembretes = lembretes.sorted { $0.hora < $1.hora }
    }

    // MARK: - Lembretes rápidos

    public mutating func lembrar(_ l: LembreteRapido) {
        lembretes.append(l)
        lembretes.sort { $0.hora < $1.hora }
    }

    /// Marca "na tela" e devolve os que venceram agora, cada um uma vez. Atrasado (Mac dormindo) também vale.
    public mutating func lembretesVencidos(agora: Date) -> [LembreteRapido] {
        var novos: [LembreteRapido] = []
        for i in lembretes.indices where !lembretes[i].naTela && lembretes[i].hora <= agora {
            lembretes[i].naTela = true
            novos.append(lembretes[i])
        }
        return novos
    }

    /// "Feito" ou cancelar: sai da lista.
    public mutating func concluirLembrete(_ id: UUID) {
        lembretes.removeAll { $0.id == id }
    }

    public mutating func adiarLembrete(_ id: UUID, agora: Date) {
        guard let i = lembretes.firstIndex(where: { $0.id == id }) else { return }
        lembretes[i].hora = agora.addingTimeInterval(AgendaDeLembretes.adiamento)
        lembretes[i].naTela = false
        lembretes.sort { $0.hora < $1.hora }
    }

    private mutating func inserir(_ p: PedidoAgendado) {
        pedidos.append(p)
        pedidos.sort { $0.quando.alvo < $1.quando.alvo }
    }

    public mutating func agendar(_ pedido: PedidoAgendado, agora: Date) throws(RecusaDoAgendamento) {
        var p = pedido
        if p.texto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { throw .textoVazio }
        if p.texto.count > Agenda.limiteDeTexto { throw .textoLongo }
        if p.quando.alvo <= agora { throw .horaPassada }
        switch p.destino {
        case .sessao(let id, _):
            if linkSeguroDaSessao(id) == nil { throw .destinoInvalido }
        case .novaSessao(let pasta):
            if !pasta.hasPrefix("/") { throw .destinoInvalido }
            p.destino = .novaSessao(pasta: URL(fileURLWithPath: pasta).standardizedFileURL.path)
        case .orca(let sessao, _):
            if !idSeguroDoOrca(sessao) { throw .destinoInvalido }
        case .novaNoOrca(let worktree, _, let agente):
            if worktree.isEmpty || worktree.hasPrefix("-") || !idSeguroDoOrca(agente) { throw .destinoInvalido }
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
        emEnvio.append(contentsOf: prontos.filter { agora.timeIntervalSince($0.quando.alvo) <= Agenda.validadeDoAtraso })
        return prontos.map { p in
            let atraso = agora.timeIntervalSince(p.quando.alvo)
            return Vencimento(pedido: p, atraso: atraso, perdido: atraso > Agenda.validadeDoAtraso)
        }
    }

    /// Desfaz `vencidos` para os pedidos dados: saem de `emEnvio` e voltam à lista, sem mexer em `tentativas`.
    public mutating func desfazerVencimento(_ devolvidos: [PedidoAgendado]) {
        let ids = Set(devolvidos.map(\.id))
        emEnvio.removeAll { ids.contains($0.id) }
        for p in devolvidos where !pedidos.contains(where: { $0.id == p.id }) { inserir(p) }
    }

    /// Devolve à lista um pedido que não saiu. `false` = desistiu (esgotou as tentativas) e não volta.
    public mutating func devolver(_ p: PedidoAgendado, agora: Date) -> Bool {
        concluirEnvio(p.id)
        var novo = p
        novo.tentativas += 1
        if novo.tentativas >= Agenda.maxTentativas { return false }
        novo.proximaTentativa = agora.addingTimeInterval(Agenda.intervaloEntreTentativas)
        inserir(novo)
        return true
    }

    /// O pedido teve resultado: sai de `emEnvio`.
    public mutating func concluirEnvio(_ id: UUID) {
        emEnvio.removeAll { $0.id == id }
    }

    public mutating func avisar(_ texto: String, enviado: Bool) {
        avisos.append(AvisoDaAgenda(texto: texto, enviado: enviado))
    }

    public mutating func dispensar(_ id: UUID) {
        avisos.removeAll { $0.id == id }
    }

    /// Ao abrir o Inari: o que estava em envio vira aviso "não sei se saiu". Nunca reenvia.
    public mutating func recuperarAoAbrir() {
        for p in emEnvio {
            avisar(
                tr("Não sei se o pedido para \(p.destino.nome) saiu: o Inari fechou no meio do envio. Confira a sessão.",
                   "I do not know whether the request to \(p.destino.nome) went out: Inari closed mid-send. Check the session."),
                enviado: false)
        }
        emEnvio = []
    }

    public static func decodificar(_ dados: Data) -> Agenda? {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return (try? d.decode(Formato.self, from: dados)).map {
            Agenda(pedidos: $0.pedidos, avisos: $0.avisos ?? [], emEnvio: $0.emEnvio ?? [], lembretes: $0.lembretes ?? [])
        }
    }

    public func codificar() -> Data {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.sortedKeys]
        return (try? e.encode(Formato(pedidos: pedidos, avisos: avisos, emEnvio: emEnvio, lembretes: lembretes))) ?? Data("{\"pedidos\":[]}".utf8)
    }

    private struct Formato: Codable {
        var pedidos: [PedidoAgendado]
        var avisos: [AvisoDaAgenda]?
        var emEnvio: [PedidoAgendado]?
        var lembretes: [LembreteRapido]?
    }
}

/// A hora em que a cota renova, mais `Agenda.margemDaCota`; `nil` se não há renovação futura conhecida.
/// Janela esgotada (uso >= 100) sem renovação futura: `nil` (não cai na 5 h).
/// Janelas esgotadas (uso >= 100): a que renova mais tarde. Nenhuma esgotada: a de 5 h, senão a da semana.
public func alvoDaCotaRenovar(cincoHoras: Janela?, semana: Janela?, agora: Date) -> Date? {
    let janelas = [cincoHoras, semana].compactMap { $0 }
    let futuras = janelas.filter { ($0.renovaEm ?? .distantPast) > agora }
    let base: Date?
    // Esgotada sem hora futura de renovação: não há o que esperar (nunca cai na 5 h).
    if janelas.contains(where: { $0.uso >= 100 && ($0.renovaEm ?? .distantPast) <= agora }) {
        return nil
    }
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
    let dias = diasDaSemana()
    return "\(dias[((c.weekday ?? 1) - 1) % 7]) \(hhmm)"
}

/// O texto do cartão de resultado. `resultado == nil`: o pedido passou da validade e não foi enviado.
public func textoDoVencimento(_ v: Vencimento, resultado: ResultadoDoEnvio?, agora: Date, fuso: TimeZone) -> String {
    let nome = v.pedido.destino.nome
    guard let resultado else {
        let hora = horaDoPedido(v.pedido.quando.alvo, agora: agora, fuso: fuso)
        return tr("Pedido para \(nome) das \(hora) não foi enviado: passou da hora há mais de 12 h.", "The request to \(nome) scheduled for \(hora) was not sent: it was more than 12 h past due.")
    }
    switch resultado {
    case .enviou:
        if v.atraso <= Agenda.atrasoTolerado { return tr("Pedido agendado enviado a \(nome).", "Scheduled request sent to \(nome).") }
        let duracao = duracaoCurta(v.atraso)
        let atraso = tr("Pedido agendado enviado a \(nome), com \(duracao) de atraso", "Scheduled request sent to \(nome), \(duracao) late")
        // Com retentativa, o atraso veio do operador ocupado, não do sono.
        return v.pedido.tentativas > 0
            ? atraso + "."
            : atraso + tr(" (o Mac dormia ou o Inari estava fechado).", " (the Mac was asleep or Inari was closed).")
    case .semPermissao:
        return tr("Sem permissão de Acessibilidade: o pedido para \(nome) não foi enviado.", "No Accessibility permission: the request to \(nome) was not sent.")
    case .naoAchou:
        return tr("Não consegui enviar o pedido para \(nome) (não achei a tela).", "Could not send the request to \(nome) (could not find the window).")
    case .rascunho:
        return tr("Não consegui enviar o pedido para \(nome) (havia rascunho no campo).", "Could not send the request to \(nome) (there was a draft in the field).")
    case .ocupado:
        return tr("Não consegui enviar o pedido para \(nome) (você estava digitando).", "Could not send the request to \(nome) (you were typing).")
    case .sessaoInvalida:
        return tr("Não consegui enviar o pedido para \(nome) (sessão inválida).", "Could not send the request to \(nome) (invalid session).")
    case .semConfirmacao:
        return tr("Enviei o pedido para \(nome), mas não consegui confirmar: confira a sessão.", "I sent the request to \(nome), but could not confirm it: check the session.")
    }
}

/// Id que vai como argumento do `orca`: letras, números, `-` e `_`, sem começar por `-` (não vira opção).
func idSeguroDoOrca(_ id: String) -> Bool {
    !id.isEmpty && !id.hasPrefix("-") && id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }
}
