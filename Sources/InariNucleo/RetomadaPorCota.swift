import Foundation

/// Sessão do app do Claude que parou porque a cota acabou (`StopFailure` `rate_limit`).
public struct ParadaPorCota: Codable, Sendable, Equatable {
    public var sessao: String
    public var sessaoDoApp: String
    public var pasta: String
    public var paradaEm: Date
    /// Hora de renovação lida do texto da mensagem de erro, se veio.
    public var renovaEm: Date?
    /// `transcript_path` do hook: conferido antes do envio (o operador pode ter retomado com o Inari fechado).
    public var transcricao: String?
    /// Parou de novo logo depois de uma retomada automática: só a troca de conta ou a hora do texto a retomam.
    public var semGatilhoDeLeitura: Bool

    public init(
        sessao: String, sessaoDoApp: String, pasta: String, paradaEm: Date, renovaEm: Date? = nil,
        transcricao: String? = nil, semGatilhoDeLeitura: Bool = false
    ) {
        self.sessao = sessao
        self.sessaoDoApp = sessaoDoApp
        self.pasta = pasta
        self.paradaEm = paradaEm
        self.renovaEm = renovaEm
        self.transcricao = transcricao
        self.semGatilhoDeLeitura = semGatilhoDeLeitura
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sessao = try c.decode(String.self, forKey: .sessao)
        sessaoDoApp = try c.decode(String.self, forKey: .sessaoDoApp)
        pasta = try c.decode(String.self, forKey: .pasta)
        paradaEm = try c.decode(Date.self, forKey: .paradaEm)
        renovaEm = try c.decodeIfPresent(Date.self, forKey: .renovaEm)
        transcricao = try c.decodeIfPresent(String.self, forKey: .transcricao)
        semGatilhoDeLeitura = try c.decodeIfPresent(Bool.self, forKey: .semGatilhoDeLeitura) ?? false
    }
}

/// O que vai para `paradas-por-cota.json`: as paradas e a hora da última retomada automática de cada sessão do app.
public struct EstadoDaRetomada: Codable, Sendable, Equatable {
    public var paradas: [ParadaPorCota]
    public var retomadas: [String: Date]

    public init(paradas: [ParadaPorCota] = [], retomadas: [String: Date] = [:]) {
        self.paradas = paradas
        self.retomadas = retomadas
    }

    /// Aceita também o formato antigo (só a lista de paradas).
    public static func decodificar(_ dados: Data) -> EstadoDaRetomada? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let e = try? decoder.decode(EstadoDaRetomada.self, from: dados) { return e }
        if let lista = try? decoder.decode([ParadaPorCota].self, from: dados) { return EstadoDaRetomada(paradas: lista) }
        return nil
    }

    /// Arquivo ausente = vazio. Arquivo que não decodifica vai para `<arquivo>.bak` (substitui um antigo) e a fila volta vazia.
    public static func carregar(_ arquivo: URL) -> EstadoDaRetomada {
        guard let dados = try? Data(contentsOf: arquivo) else { return EstadoDaRetomada() }
        if let lido = decodificar(dados) { return lido }
        let fm = FileManager.default
        let bak = URL(fileURLWithPath: arquivo.path + ".bak")
        try? fm.removeItem(at: bak)
        try? fm.moveItem(at: arquivo, to: bak)
        return EstadoDaRetomada()
    }

    public func codificar() -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(self)) ?? Data()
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
        let s = segundosRestantes(agora: agora)
        return tr(
            "Retomando \(n) \(n == 1 ? "sessão" : "sessões") em \(s) s",
            "Resuming \(n) \(n == 1 ? "session" : "sessions") in \(s) s")
    }
}

/// Registra as sessões paradas por cota e conduz a contagem de retomada. Pura: o relógio vem de fora (INA-F47).
public struct RetomadaPorCota: Sendable, Equatable {
    public static let duracaoDaContagem: TimeInterval = 30
    public static let margemDaRenovacao: TimeInterval = 60
    public static let validade: TimeInterval = 8 * 86_400
    /// Parada até 15 min depois de uma retomada automática não reabre pela leitura de cota (evita laço).
    public static let janelaDoFreio: TimeInterval = 15 * 60

    public private(set) var paradas: [ParadaPorCota]
    public private(set) var contagem: ContagemDeRetomada?
    /// `sessaoDoApp` → hora da última retomada automática.
    public private(set) var retomadas: [String: Date]

    public init(paradas: [ParadaPorCota] = []) {
        self.paradas = paradas
        self.retomadas = [:]
    }

    public init(estado: EstadoDaRetomada) {
        self.paradas = estado.paradas
        self.retomadas = estado.retomadas
    }

    public var estado: EstadoDaRetomada { EstadoDaRetomada(paradas: paradas, retomadas: retomadas) }

    /// `true` se `paradas` ou `contagem` mudou.
    public mutating func registrar(_ e: Envelope, agora: Date) -> Bool {
        let evento = e.evento
        if evento.nome == "StopFailure" {
            guard evento.erro == "rate_limit", e.produtoEfetivo == .claude, let app = e.sessaoDoApp else { return false }
            let renova = [evento.ultimaMensagem, evento.detalhesDoErro].compactMap { $0 }
                .lazy.compactMap { horaDaRenovacao($0, depoisDe: agora) }.first
            let freio = retomadas[app].map { agora.timeIntervalSince($0) < Self.janelaDoFreio } ?? false
            let parada = ParadaPorCota(
                sessao: evento.sessao, sessaoDoApp: app, pasta: evento.pasta, paradaEm: agora, renovaEm: renova,
                transcricao: evento.transcricao, semGatilhoDeLeitura: freio)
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
        let antes = (paradas, contagem, retomadas)
        paradas.removeAll { agora.timeIntervalSince($0.paradaEm) > Self.validade }
        retomadas = retomadas.filter { agora.timeIntervalSince($0.value) < Self.janelaDoFreio }
        if contagem == nil {
            let prontas = paradas.filter { pronta($0, cota: cotaDaContaAtiva, troca: contaTrocouEm, agora: agora) }
            if !prontas.isEmpty {
                contagem = ContagemDeRetomada(sessoes: prontas, terminaEm: agora.addingTimeInterval(Self.duracaoDaContagem))
            }
        }
        return antes.0 != paradas || antes.1 != contagem || antes.2 != retomadas
    }

    public mutating func cancelar() {
        guard let c = contagem else { return }
        let ids = Set(c.sessoes.map(\.sessao))
        paradas.removeAll { ids.contains($0.sessao) }
        contagem = nil
    }

    /// Contagem vencida: devolve as sessões (uma por sessão do app) para o app mandar a mensagem, e as tira da lista.
    public mutating func concluir(agora: Date) -> [ParadaPorCota]? {
        guard let c = contagem, c.terminaEm <= agora else { return nil }
        let ids = Set(c.sessoes.map(\.sessao))
        paradas.removeAll { ids.contains($0.sessao) }
        contagem = nil
        var vistas = Set<String>()
        let unicas = c.sessoes.filter { vistas.insert($0.sessaoDoApp).inserted }
        for s in unicas { retomadas[s.sessaoDoApp] = agora }
        return unicas
    }

    private func pronta(_ p: ParadaPorCota, cota: Cota?, troca: Date?, agora: Date) -> Bool {
        if let troca, troca > p.paradaEm { return true }
        if !p.semGatilhoDeLeitura, let cota, let lida = cota.lidaEm, lida > p.paradaEm, cota.erro == nil,
           let semana = cota.semana, semana.uso < 100, (cota.cincoHoras?.uso ?? 0) < 100 {
            return true
        }
        if let renova = p.renovaEm, renova.addingTimeInterval(Self.margemDaRenovacao) <= agora { return true }
        return false
    }
}

/// O último turno da conversa principal ainda é o erro de limite: ninguém escreveu depois.
/// `texto` é o fim do JSONL da transcrição; linha que não decodifica (a primeira, cortada) é ignorada.
public func transcricaoAindaParadaPorCota(_ texto: String) -> Bool {
    for linha in texto.split(whereSeparator: \.isNewline).reversed() {
        guard let dados = linha.data(using: .utf8),
              let obj = (try? JSONSerialization.jsonObject(with: dados)) as? [String: Any],
              let tipo = obj["type"] as? String, tipo == "user" || tipo == "assistant"
        else { continue }
        if (obj["isSidechain"] as? Bool) == true { continue }
        return tipo == "assistant" && (obj["isApiErrorMessage"] as? Bool) == true && (obj["error"] as? String) == "rate_limit"
    }
    return false
}

/// Não escreve no Claude enquanto o operador digita nele (tecla há menos de 5 s com o Claude na frente).
public func podeEscreverAgora(claudeNaFrente: Bool, segundosDesdeTecla: TimeInterval) -> Bool {
    !claudeNaFrente || segundosDesdeTecla >= 5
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
            guard let d = calendario.date(from: comps),
                  calendario.component(.month, from: d) == indice + 1, calendario.component(.day, from: d) == dia
            else { continue }
            if d > depoisDe { return d }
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
