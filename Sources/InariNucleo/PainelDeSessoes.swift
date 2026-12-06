import Foundation

// Montagem do painel da aba Sessões a partir da `LeituraDoKit`. Porta a regra de `sessoes.mjs` do kit:
// estado por urgência, esteira, tempo por etapa, entregues e sessões sem item. Tudo puro.

/// Da mais urgente para o operador à menos: a ordem dos `case` é a ordem de exibição.
public enum EstadoDaSessao: String, CaseIterable, Sendable {
    case esperando
    case parada
    case noPR = "no-pr"
    case revisando
    case trabalhando
    case faltaFechar = "falta-fechar"

    public var rotulo: String {
        switch self {
        case .esperando: tr("esperando você", "waiting for you")
        case .parada: tr("parada", "stalled")
        case .noPR: tr("no PR", "in PR")
        case .revisando: tr("em revisão", "in review")
        case .trabalhando: tr("trabalhando", "working")
        case .faltaFechar: tr("falta fechar", "needs closing")
        }
    }

    fileprivate var urgencia: Int { Self.allCases.firstIndex(of: self) ?? Self.allCases.count }
}

public enum PassoNaEsteira: Sendable, Equatable { case feito, agora, falta }

public struct EtapaNaEsteira: Sendable, Equatable {
    public let nome: String
    public let passo: PassoNaEsteira
}

/// Leitura do app mais velha que isto não decide nada.
let leituraFrescaSegundos: TimeInterval = 180
/// Dona sem rodar há mais que isto, sem pergunta aberta, conta como parada.
let paradaAposSegundos: TimeInterval = 30 * 60
private let janelaDeEntregues: TimeInterval = 30 * 86_400

private var nomesDaEsteira: [String] {
    [tr("planejamento", "planning"), tr("execução", "execution"), tr("revisão", "review"), "PR", tr("entregue", "delivered")]
}
private let ordemDasEtapas = ["planejamento", "execucao", "revisao", "pr"]

/// O nome de uma etapa do kit (`"execucao"`) na língua do app; chave desconhecida sai como veio.
public func nomeDaEtapa(_ chave: String) -> String {
    ordemDasEtapas.firstIndex(of: chave).map { nomesDaEsteira[$0] } ?? chave
}

public func esteira(_ etapa: String?) -> [EtapaNaEsteira] {
    let pos = etapa.flatMap { ordemDasEtapas.firstIndex(of: $0) } ?? 0
    return nomesDaEsteira.enumerated().map { i, nome in
        EtapaNaEsteira(nome: nome, passo: i < pos ? .feito : i == pos ? .agora : .falta)
    }
}

/// `menos de 1 min`, `7 min`, `1 h 5 min`, `1 d 2 h`: sem segundos, arredondando para baixo.
public func duracaoLegivel(_ segundos: TimeInterval) -> String {
    let min = Int((max(0, segundos) / 60).rounded(.down))
    if min < 1 { return tr("menos de 1 min", "less than 1 min") }
    if min < 60 { return "\(min) min" }
    let h = min / 60
    if h < 24 { return min % 60 != 0 ? "\(h) h \(min % 60) min" : "\(h) h" }
    return h % 24 != 0 ? "\(h / 24) d \(h % 24) h" : "\(h / 24) d"
}

public struct TempoDeEtapa: Sendable, Equatable {
    public let etapa: String
    public let segundos: TimeInterval
    public let atual: Bool
}

public struct TemposDoItem: Sendable, Equatable {
    public let etapas: [TempoDeEtapa]
    public let total: TimeInterval?
    public let semRegistro: Bool
}

/// Quanto o item ficou em cada etapa, pelo `historico`: a etapa que volta soma, a última conta até `agora`.
public func temposDasEtapas(_ item: ItemDoKit, agora: Date) -> TemposDoItem {
    let marcos = item.historico.filter { ordemDasEtapas.contains($0.etapa) }
    let desde = ([item.criadoEm, marcos.first?.em] as [Date?]).compactMap { $0 }.min()
    let total = desde.map { max(0, agora.timeIntervalSince($0)) }
    guard let ultimo = marcos.last else { return TemposDoItem(etapas: [], total: total, semRegistro: true) }
    var soma: [String: TimeInterval] = [:]
    for (n, m) in marcos.enumerated() {
        let fim = n + 1 < marcos.count ? marcos[n + 1].em : agora
        soma[m.etapa, default: 0] += max(0, fim.timeIntervalSince(m.em))
    }
    let etapas = ordemDasEtapas.compactMap { e in
        soma[e].map { TempoDeEtapa(etapa: e, segundos: $0, atual: e == ultimo.etapa) }
    }
    return TemposDoItem(etapas: etapas, total: total, semRegistro: false)
}

/// O estado de um item vivo, pela primeira regra que casa: a pessoa antes da dona, a dona antes da etapa.
/// `estado == nil` é item sem dona (vai para a fila, não é cartão).
public func estadoDoItem(
    _ item: ItemDoKit, sessao: SessaoDoApp?, perguntas: [PerguntaDoKit], fresca: Bool, agora: Date
) -> (estado: EstadoDaSessao?, motivo: String?) {
    if !perguntas.isEmpty { return (.esperando, nil) }
    guard item.sessao != nil else { return (nil, nil) }
    if fresca {
        if let s = sessao, s.arquivada, s.prEstado == "MERGED" {
            let pr = s.pr.map { " #\($0)" } ?? ""
            return (.faltaFechar, tr(
                "A dona foi arquivada com o PR\(pr) mesclado, sem gravar a entrega.",
                "The owner session was archived with PR\(pr) merged, without recording the delivery."))
        }
        if let s = sessao, s.arquivada { return (.parada, tr("A dona foi arquivada sem gravar a entrega.", "The owner session was archived without recording the delivery.")) }
        guard let s = sessao else { return (.parada, tr("A sessão dona não está aberta no app.", "The owner session is not open in the app.")) }
        let quieta = s.ultimaAtividade.map { agora.timeIntervalSince($0) } ?? 0
        if !s.rodando, quieta > paradaAposSegundos {
            return (.parada, tr("Sem movimento: a dona terminou o turno sem entregar.", "No activity: the owner session ended its turn without delivering."))
        }
    }
    switch item.etapa {
    case "pr": return (.noPR, nil)
    case "revisao": return (.revisando, nil)
    default: return (.trabalhando, nil)
    }
}

public struct CartaoDeSessao: Sendable, Equatable, Identifiable {
    public let id: String
    public let item: ItemDoKit
    public let estado: EstadoDaSessao
    public let motivo: String?
    public let rodando: Bool
    public let pr: Int?
    public let prEstado: String?
    public let ultimaAtividade: Date?
    public let link: URL?
    public let perguntas: [PerguntaDoKit]
    public let esteira: [EtapaNaEsteira]
    public let tempos: TemposDoItem
    public let custo: CustoDoItem?
}

public struct GrupoDeSessoes: Sendable, Equatable, Identifiable {
    /// O projeto em minúsculas (o grupo "Sem pasta" tem id próprio, que não colide com projeto real).
    public let id: String
    public let projeto: String
    public let sessoes: [CartaoDeSessao]
    public let outras: [SessaoDoApp]
}

public struct PainelDeSessoes: Sendable, Equatable {
    public let grupos: [GrupoDeSessoes]
    /// Itens sem dona de todos os projetos, por projeto (sem caixa) e depois número.
    public let fila: [ItemDoKit]
    public let entregues: [ItemDoKit]
    public let emAndamento: Int
    public let fresca: Bool
    public let lidoEm: Date?
    public let ausente: ModoAusente?

    public static let vazio = PainelDeSessoes(
        grupos: [], fila: [], entregues: [], emAndamento: 0, fresca: false, lidoEm: nil, ausente: nil)
}

/// O número no fim do id (`F60` → 60); sem número, vai para o fim.
private func ordemDoNumero(_ numero: String) -> Int {
    Int(numero.reversed().prefix(while: { $0.isASCII && $0.isNumber }).reversed().map(String.init).joined()) ?? Int.max
}

private func casaComOCodigo(_ titulo: String, codigo: String) -> Bool {
    guard titulo.range(of: codigo, options: [.anchored, .caseInsensitive]) != nil else { return false }
    let resto = titulo.dropFirst(codigo.count)
    guard let c = resto.first else { return true }
    return !(c.isASCII && c.isNumber)
}

private let chaveSemPasta = "\u{0}sem-pasta"

public func montarPainel(_ leitura: LeituraDoKit, agora: Date) -> PainelDeSessoes {
    let app = leitura.app
    let fresca = app.lidoEm.map { agora.timeIntervalSince($0) <= leituraFrescaSegundos } ?? false
    let doApp = Dictionary(app.sessoes.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })

    var entregues: [(Date, ItemDoKit)] = []
    var vivos: [ItemDoKit] = []
    for i in leitura.itens {
        if i.entrega != nil, let quando = i.entrega?.em ?? i.atualizadoEm,
           agora.timeIntervalSince(quando) <= janelaDeEntregues {
            entregues.append((quando, i))
        } else if !["feito", "parado", "descartado"].contains(i.etapa ?? "") {
            vivos.append(i)
        }
    }

    func donaDe(_ i: ItemDoKit) -> SessaoDoApp? {
        let gravada = i.sessao.flatMap { doApp[$0] }
        if let g = gravada, !g.arquivada { return g }
        let codigo = "\(i.sigla)-\(i.numero)"
        return app.sessoes.first { !$0.arquivada && $0.projeto?.lowercased() == i.projeto.lowercased() && casaComOCodigo($0.titulo, codigo: codigo) }
            ?? gravada
    }

    struct Parcial {
        var cartoes: [CartaoDeSessao] = []
        var outras: [SessaoDoApp] = []
        var nome: String
    }
    var porProjeto: [String: Parcial] = [:]
    var fila: [ItemDoKit] = []
    func parcial(_ chave: String, nome: String) -> Parcial { porProjeto[chave] ?? Parcial(nome: nome) }
    var donas: Set<String> = []

    for i in vivos {
        let sessao = donaDe(i)
        if let s = i.sessao { donas.insert(s) }
        if let s = sessao { donas.insert(s.id) }
        let minhas = leitura.perguntas.filter { p in
            guard p.projeto == i.projeto else { return false }
            if let it = p.item, it.caseInsensitiveCompare(i.numero) == .orderedSame
                || it.caseInsensitiveCompare(i.rotulo) == .orderedSame { return true }
            if let s = i.sessao, p.sessao == s { return true }
            return false
        }
        // Dona achada pelo título vale como dona gravada.
        let efetivo = (i.sessao == nil && sessao != nil)
            ? ItemDoKit(
                id: i.id, projeto: i.projeto, numero: i.numero, sigla: i.sigla, titulo: i.titulo, etapa: i.etapa,
                sessao: sessao?.id, pr: i.pr, historico: i.historico, criadoEm: i.criadoEm,
                atualizadoEm: i.atualizadoEm, andamento: i.andamento, entrega: i.entrega)
            : i
        let (estado, motivo) = estadoDoItem(efetivo, sessao: sessao, perguntas: minhas, fresca: fresca, agora: agora)
        guard let estado else {
            fila.append(i)
            continue
        }
        let chave = i.projeto.lowercased()
        var g = parcial(chave, nome: i.projeto)
        let pr = i.pr ?? sessao?.pr
        g.cartoes.append(CartaoDeSessao(
            id: i.id, item: i, estado: estado, motivo: motivo, rodando: fresca && (sessao?.rodando ?? false),
            pr: pr, prEstado: (pr != nil && sessao?.pr == pr) ? sessao?.prEstado : nil,
            ultimaAtividade: sessao?.ultimaAtividade, link: sessao?.link, perguntas: minhas,
            esteira: esteira(i.etapa), tempos: temposDasEtapas(i, agora: agora), custo: leitura.custos[i.id]))
        porProjeto[chave] = g
    }

    for s in app.sessoes {
        guard !s.arquivada, !donas.contains(s.id) else { continue }
        let chave = s.projeto?.lowercased() ?? chaveSemPasta
        var g = parcial(chave, nome: s.projeto ?? tr("Sem pasta", "No folder"))
        // Como nos cartões: "rodando" só vale com o status do app fresco.
        g.outras.append(SessaoDoApp(
            id: s.id, titulo: s.titulo, projeto: s.projeto, arquivada: s.arquivada, rodando: fresca && s.rodando,
            pr: s.pr, prEstado: s.prEstado, ultimaAtividade: s.ultimaAtividade, link: s.link))
        porProjeto[chave] = g
    }

    func maisUrgente(_ g: GrupoDeSessoes) -> Int { g.sessoes.first?.estado.urgencia ?? EstadoDaSessao.allCases.count }
    let grupos = porProjeto.map { chave, g -> GrupoDeSessoes in
        GrupoDeSessoes(
            id: chave, projeto: g.nome,
            sessoes: g.cartoes.sorted {
                ($0.estado.urgencia, ordemDoNumero($0.item.numero)) < ($1.estado.urgencia, ordemDoNumero($1.item.numero))
            },
            outras: g.outras.sorted {
                ($0.ultimaAtividade ?? .distantPast) > ($1.ultimaAtividade ?? .distantPast)
            })
    }.sorted { (maisUrgente($0), $0.projeto.lowercased()) < (maisUrgente($1), $1.projeto.lowercased()) }

    return PainelDeSessoes(
        grupos: grupos,
        fila: fila.sorted {
            ($0.projeto.lowercased(), ordemDoNumero($0.numero)) < ($1.projeto.lowercased(), ordemDoNumero($1.numero))
        },
        entregues: entregues.sorted { $0.0 > $1.0 }.map(\.1),
        emAndamento: grupos.reduce(0) { $0 + $1.sessoes.filter { $0.estado != .faltaFechar }.count },
        fresca: fresca, lidoEm: app.lidoEm, ausente: leitura.ausente)
}

/// Quantos itens foram entregues no mesmo dia de `agora` (pelo `calendario`): `entrega.em`, senão `atualizadoEm`.
public func entreguesHoje(_ itens: [ItemDoKit], agora: Date, calendario: Calendar) -> Int {
    itens.filter { i in
        guard let quando = i.entrega?.em ?? i.atualizadoEm else { return false }
        return calendario.isDate(quando, inSameDayAs: agora)
    }.count
}

private func formatador(casas: Int) -> NumberFormatter {
    let f = NumberFormatter()
    f.locale = IdiomaDoApp.vigente.locale
    f.numberStyle = .decimal
    f.usesGroupingSeparator = true
    f.minimumFractionDigits = casas
    f.maximumFractionDigits = casas
    f.roundingMode = .halfUp
    return f
}

/// `50,5 M` a partir de 1 milhão; abaixo, `850k` arredondado, com ponto de milhar.
public func abreviarTokens(_ n: Double) -> String {
    if n >= 1_000_000 {
        return (formatador(casas: 1).string(from: NSNumber(value: n / 1_000_000)) ?? "") + " M"
    }
    return (formatador(casas: 0).string(from: NSNumber(value: (n / 1000).rounded())) ?? "") + "k"
}

public func textoDoCusto(_ c: CustoDoItem) -> String {
    let inteiro = formatador(casas: 0)
    let chamadas = inteiro.string(from: NSNumber(value: c.chamadas)) ?? "\(c.chamadas)"
    let compactacoes = inteiro.string(from: NSNumber(value: c.compactacoes)) ?? "\(c.compactacoes)"
    let contexto = inteiro.string(from: NSNumber(value: (Double(c.contextoMax) / 1000).rounded())) ?? ""
    let chamadasPt = c.chamadas == 1 ? "\(chamadas) chamada" : "\(chamadas) chamadas"
    let compactacoesPt = c.compactacoes == 1 ? "\(compactacoes) compactação" : "\(compactacoes) compactações"
    let chamadasEn = c.chamadas == 1 ? "\(chamadas) call" : "\(chamadas) calls"
    let compactacoesEn = c.compactacoes == 1 ? "\(compactacoes) compaction" : "\(compactacoes) compactions"
    return tr(
        "\(abreviarTokens(c.equivalente)) tokens-equivalentes · \(chamadasPt) · "
            + "\(compactacoesPt) · contexto máx. \(contexto)k",
        "\(abreviarTokens(c.equivalente)) equivalent tokens · \(chamadasEn) · "
            + "\(compactacoesEn) · max context \(contexto)k")
}
