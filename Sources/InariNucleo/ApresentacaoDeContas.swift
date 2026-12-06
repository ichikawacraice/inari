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
    /// Quando a semana renova; desempata a troca sugerida.
    public var semanaRenovaEm: Date? = nil
    /// `23:40` hoje, `sáb 01:00` outro dia.
    public var renovaCincoHoras: String? = nil
    /// Só o dia: `seg`; `hoje` se renova hoje.
    public var renovaSemana: String? = nil
    /// `usoCincoHoras >= limiarVermelho`.
    public var cincoHorasNoLimite: Bool = false
    /// Hora da última leitura sem erro; `nil` sem leitura.
    public var lidaEm: Date? = nil
    public var produto: Produto = .claude
    /// Quando a janela de 5 h renova; alimenta a previsão do fim da cota.
    public var cincoHorasRenovaEm: Date? = nil
    /// `acaba ~21:40 no ritmo atual`; o modelo preenche.
    public var previsaoDeFim: String? = nil

    public static let limiarVermelho = 85.0

    /// A maior das duas janelas lidas (rótulo é chave, `"5 h"` ou `"semana"`: mostre por `rotuloDaJanela`); no empate, a de 5 h (renova antes). `nil` sem nenhuma.
    public var maiorCota: (rotulo: String, uso: Double)? {
        [("5 h", usoCincoHoras), ("semana", usoSemana)]
            .compactMap { rotulo, uso in uso.map { (rotulo: rotulo, uso: $0) } }
            .max(by: { $0.uso < $1.uso })
    }
}

func diasDaSemana() -> [String] {
    IdiomaDoApp.vigente == .ingles
        ? ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        : ["dom", "seg", "ter", "qua", "qui", "sex", "sáb"]
}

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
    let dia = diasDaSemana()[(cal.component(.weekday, from: d) - 1) % 7]
    return "\(dia) \(horaMinuto(d, cal))"
}

/// `hoje` se for hoje; senão só o dia abreviado (`seg`).
private func diaDaRenovacao(_ d: Date, agora: Date, fuso: TimeZone) -> String {
    let cal = calendario(fuso)
    if cal.isDate(d, inSameDayAs: agora) { return tr("hoje", "today") }
    return diasDaSemana()[(cal.component(.weekday, from: d) - 1) % 7]
}

private func textoDaJanela(_ rotulo: String, _ janela: Janela?, agora: Date, fuso: TimeZone) -> String {
    guard let janela else { return "\(rotulo) —" }
    var texto = "\(rotulo) \(Int(janela.uso.rounded()))%"
    if let r = janela.renovaEm { texto += " · \(tr("renova", "resets")) \(renovacao(r, agora: agora, fuso: fuso))" }
    return texto
}

private func idade(_ desde: Date, agora: Date) -> String {
    let s = max(0, agora.timeIntervalSince(desde))
    if s < 60 { return tr("agora", "just now") }
    if s < 3600 { return tr("há \(Int(s / 60)) min", "\(Int(s / 60)) min ago") }
    if s < 86400 { return tr("há \(Int(s / 3600)) h", "\(Int(s / 3600)) h ago") }
    return tr("há \(Int(s / 86400)) d", "\(Int(s / 86400)) d ago")
}

private func leituraDe(_ cota: Cota?, agora: Date, fuso: TimeZone) -> (texto: String, semLeitura: Bool) {
    guard let cota, cota.erro != nil || cota.lidaEm != nil else {
        return (tr("Sem leitura · nunca lida", "No reading · never read"), true)
    }
    if cota.erro == nil, let lida = cota.lidaEm {
        let cal = calendario(fuso)
        if cal.isDate(lida, inSameDayAs: agora) { return (tr("lida às \(horaMinuto(lida, cal))", "read at \(horaMinuto(lida, cal))"), false) }
        let c = cal.dateComponents([.day, .month], from: lida)
        let quando = "\(doisDigitos(c.day ?? 0))/\(doisDigitos(c.month ?? 0)) \(horaMinuto(lida, cal))"
        return (tr("lida em \(quando)", "read on \(quando)"), false)
    }
    var texto = tr("Sem leitura · ", "No reading · ")
    if let lida = cota.lidaEm { texto += tr("última \(idade(lida, agora: agora))", "last \(idade(lida, agora: agora))") } else { texto += tr("nunca lida", "never read") }
    switch cota.erro {
    case .venceu: texto += tr(" (login vencido)", " (login expired)")
    case .limite:
        if let t = cota.tentarDepois {
            let hora = horaMinuto(t, calendario(fuso))
            texto += tr(" (limite da API, tenta às \(hora))", " (API limit, retries at \(hora))")
        } else {
            texto += tr(" (limite da API)", " (API limit)")
        }
    case .rede: texto += tr(" (sem rede)", " (no network)")
    case .formato: texto += tr(" (resposta desconhecida)", " (unknown response)")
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
        if a.0.produto != b.0.produto { return a.0.produto == .claude }
        if a.2.0 != b.2.0 { return a.2.0 < b.2.0 }
        if a.2.1 != b.2.1 { return a.2.1 < b.2.1 }
        return a.1.localizedStandardCompare(b.1) == .orderedAscending
    }
    return ordenadas.map { conta, nome, _ in
        let cota = cotas[conta.id]
        let leitura = leituraDe(cota, agora: agora, fuso: fuso)
        // Erro passageiro (limite da API, rede) mantém o último uso bom: a conta em uso é lida a cada minuto e leva 429
        // com frequência (INA-F68); a pílula fica cinza pela idade (`CotaDaBarra.idadeDeParada`), não some.
        let lida = cota?.erro.map(ErroDeCota.passageiro) ?? true ? cota : nil
        let cinco = lida?.cincoHoras
        let sem = lida?.semana
        return LinhaDeConta(
            id: conta.id, nome: nome, ativa: conta.ativa,
            podeTrocar: conta.salva && !conta.ativa,
            cincoHoras: cota == nil ? "5 h ?" : textoDaJanela("5 h", cota?.cincoHoras, agora: agora, fuso: fuso),
            semana: cota == nil ? "\(tr("Semana", "Week")) ?" : textoDaJanela(tr("Semana", "Week"), cota?.semana, agora: agora, fuso: fuso),
            leitura: leitura.texto, semLeitura: leitura.semLeitura,
            usoCincoHoras: cinco?.uso, usoSemana: sem?.uso, semanaRenovaEm: sem?.renovaEm,
            renovaCincoHoras: cinco?.renovaEm.map { renovacao($0, agora: agora, fuso: fuso) },
            renovaSemana: sem?.renovaEm.map { diaDaRenovacao($0, agora: agora, fuso: fuso) },
            cincoHorasNoLimite: (cinco?.uso ?? 0) >= LinhaDeConta.limiarVermelho,
            lidaEm: lida?.lidaEm, produto: conta.produto, cincoHorasRenovaEm: cinco?.renovaEm)
    }
}

/// O que a pílula fechada mostra da conta em uso: a maior das duas janelas (5 h ou semana).
public struct CotaDaBarra: Sendable, Equatable {
    /// A partir daqui (%) o anel e o texto ficam vermelhos — o mesmo limiar do aviso de cota.
    public static let limiar = VigiaDeCotas.limiar

    /// 0–100 da maior janela; `nil` = anel cinza vazio.
    public var uso: Double?
    public var noLimite: Bool
    /// `62%`; `nil` sem leitura.
    public var texto: String?
    public var dica: String
    /// A leitura da conta em uso passou de `idadeDeParada`: o número é velho (anel em cinza).
    public var parada: Bool

    /// Mais que isso sem ler a conta em uso (o ritmo é 1 min) = leitura parada.
    public static let idadeDeParada: TimeInterval = 10 * 60

    public init(uso: Double?, noLimite: Bool, texto: String?, dica: String, parada: Bool = false) {
        self.uso = uso
        self.noLimite = noLimite
        self.texto = texto
        self.dica = dica
        self.parada = parada
    }
}

/// `nil` sem conta nenhuma; conta ativa sem leitura → `uso` nil; nenhuma ativa → `uso` nil.
public func cotaDaBarra(_ todas: [LinhaDeConta], agora: Date, fuso: TimeZone = .current) -> CotaDaBarra? {
    let linhas = todas.filter { $0.produto == .claude }
    guard !linhas.isEmpty else { return nil }
    guard let ativa = linhas.first(where: \.ativa) else {
        return CotaDaBarra(uso: nil, noLimite: false, texto: nil, dica: tr("Nenhuma conta em uso", "No account in use"))
    }
    guard let maior = ativa.maiorCota else {
        return CotaDaBarra(uso: nil, noLimite: false, texto: nil, dica: "\(ativa.nome)\n\(tr("Sem leitura ainda", "No reading yet"))")
    }
    var aviso = ""
    var parada = false
    if let lida = ativa.lidaEm, agora.timeIntervalSince(lida) > CotaDaBarra.idadeDeParada {
        parada = true
        let cal = calendario(fuso)
        let desde: String
        if cal.isDate(lida, inSameDayAs: agora) {
            desde = horaMinuto(lida, cal)
        } else {
            let c = cal.dateComponents([.day, .month], from: lida)
            desde = "\(doisDigitos(c.day ?? 0))/\(doisDigitos(c.month ?? 0)) \(horaMinuto(lida, cal))"
        }
        aviso = tr("Leitura parada desde \(desde) · abra Contas e clique em Ler cotas\n", "Reading stalled since \(desde) · open Accounts and click Read quotas\n")
    }
    var dica = "\(ativa.nome)\n\(aviso)\(tr("Mostrando", "Showing")): \(rotuloDaJanela(maior.rotulo))\n\(ativa.cincoHoras)\n\(ativa.semana)"
    if let codex = todas.first(where: { $0.produto == .codex && $0.ativa }), let uso = codex.maiorCota {
        dica += "\nCodex · \(codex.nome) · \(rotuloDaJanela(uso.rotulo)) \(Int(uso.uso.rounded()))%"
    }
    return CotaDaBarra(
        uso: maior.uso, noLimite: maior.uso >= CotaDaBarra.limiar, texto: "\(Int(maior.uso.rounded()))%",
        dica: dica, parada: parada)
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

/// A raposinha fica triste (INA-F78): a conta ativa do Claude tem o último uso bom em `VigiaDeCotas.limiar` ou mais.
/// Erro de leitura (o 429 da conta em uso é frequente) e falta de leitura não contam: isso a pílula já mostra.
public func cotaPertoDoFim(_ linhas: [LinhaDeConta]) -> Bool {
    guard let uso = linhas.first(where: { $0.ativa && $0.produto == .claude })?.maiorCota?.uso else { return false }
    return uso >= VigiaDeCotas.limiar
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
    let janela = a.janela == "semana" ? tr("semana", "week") : a.janela
    let uso = Int(a.uso.rounded())
    var texto = tr("Cota de \(janela) da conta \(nome) em \(uso)%", "\(janela) quota for account \(nome) at \(uso)%")
    if let r = a.renovaEm { texto += " · \(tr("renova", "resets")) \(renovacao(r, agora: agora, fuso: fuso))" }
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
        tr("O app do Claude vai fechar e abrir de novo na conta \(destino).", "The Claude app will close and reopen on account \(destino).")
            + textoDasConversasEmTurno(conversasEmTurno)
    }
}

/// O fim das confirmações: quantas conversas estão no meio de um turno e serão retomadas.
private func textoDasConversasEmTurno(_ conversas: [String]) -> String {
    let n = conversas.count
    if n == 0 { return tr(" Nenhuma conversa está no meio de um turno.", " No conversation is in the middle of a turn.") }
    let titulos = conversas.joined(separator: ", ")
    if n == 1 { return tr(" 1 conversa no meio de um turno será retomada: \(titulos).", " 1 conversation in the middle of a turn will be resumed: \(titulos).") }
    return tr(" \(n) conversas no meio de um turno serão retomadas: \(titulos).", " \(n) conversations in the middle of a turn will be resumed: \(titulos).")
}

private func textoDasRetomadas(_ n: Int) -> String {
    if n == 1 { return tr(" 1 conversa retomada.", " 1 conversation resumed.") }
    return n > 1 ? tr(" \(n) conversas retomadas.", " \(n) conversations resumed.") : ""
}

/// A caixa de confirmação do "Adicionar conta".
public struct ConfirmacaoDeAdicionar: Sendable, Equatable {
    /// Nome da conta em que o Claude está (e para onde volta).
    public var voltarPara: String
    public var conversasEmTurno: [String]
    public var abertaEm: Date

    public init(voltarPara: String, conversasEmTurno: [String], abertaEm: Date) {
        self.voltarPara = voltarPara
        self.conversasEmTurno = conversasEmTurno
        self.abertaEm = abertaEm
    }

    public func aceitaConfirmar(agora: Date) -> Bool {
        agora.timeIntervalSince(abertaEm) >= 0.5
    }

    public var texto: String {
        let minutos = Int(TrocaDeConta.prazoDoAdicionar.components.seconds / 60)
        return tr(
            "O Claude vai fechar e abrir na tela de entrada. Entre com a outra conta em até \(minutos) min; "
                + "depois ele volta sozinho para \(voltarPara).",
            "Claude will close and reopen on the sign-in screen. Sign in with the other account within \(minutos) min; "
                + "it will then go back to \(voltarPara) on its own.") + textoDasConversasEmTurno(conversasEmTurno)
    }
}

/// O que a aba Contas diz em cada fase do "Adicionar conta".
public func textoDaFaseDoAdicionar(_ fase: FaseDoAdicionar, voltarPara: String, fuso: TimeZone = .current) -> String {
    switch fase {
    case .fechando:
        return tr("Fechando o Claude… (pode levar até 30 s)", "Closing Claude… (may take up to 30 s)")
    case let .esperando(prazo, abriuSozinho):
        let f = DateFormatter()
        f.locale = IdiomaDoApp.vigente.locale
        f.timeZone = fuso
        f.dateFormat = "HH:mm"
        let ate = f.string(from: prazo)
        let depois = tr(" Depois ele volta sozinho para \(voltarPara).", " It will then go back to \(voltarPara) on its own.")
        if abriuSozinho { return tr("Entre com a outra conta no Claude até \(ate).", "Sign in with the other account in Claude by \(ate).") + depois }
        return tr("O Claude não abriu sozinho: abra-o e entre com a outra conta até \(ate).", "Claude did not open on its own: open it and sign in with the other account by \(ate).") + depois
    case .voltando:
        return tr("Guardando o login e voltando para \(voltarPara)… (pode levar 1 a 2 min)", "Saving the login and going back to \(voltarPara)… (may take 1 to 2 min)")
    }
}

/// O que a aba Contas diz quando o "Adicionar conta" termina bem.
public func textoDoFimDoAdicionar(_ r: ResultadoDoAdicionar, nomeDeAntes: String) -> String {
    if r.igualAAnterior { return tr("Você entrou com a mesma conta (\(nomeDeAntes)); o login dela foi atualizado.", "You signed in with the same account (\(nomeDeAntes)); its login was updated.") }
    return tr("Conta adicionada. Agora dê um nome a ela.", "Account added. Now give it a name.") + textoDasRetomadas(r.cortadas.count)
}

/// O que a aba Contas diz quando a troca termina bem.
public func textoDoFimDaTroca(_ resultado: ResultadoDaTroca, nome: String) -> String {
    if resultado.jaAtiva { return tr("Essa conta já está ativa.", "That account is already active.") }
    return tr("Agora na conta \(nome).", "Now on account \(nome).") + textoDasRetomadas(resultado.cortadas.count)
}
