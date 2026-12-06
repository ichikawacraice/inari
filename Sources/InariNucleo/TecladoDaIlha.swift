import Foundation

/// Atalho global que abre e fecha a ilha; lista fixa (valores Carbon).
public enum AtalhoDaIlha: String, Codable, Sendable, CaseIterable {
    case controleOpcaoI, controleOpcaoEspaco, controleOpcaoComandoI, desligado

    public var rotulo: String {
        switch self {
        case .controleOpcaoI: "⌃⌥I"
        case .controleOpcaoEspaco: tr("⌃⌥Espaço", "⌃⌥Space")
        case .controleOpcaoComandoI: "⌃⌥⌘I"
        case .desligado: tr("Desligado", "Off")
        }
    }

    /// `kVK_ANSI_I` = 34, `kVK_Space` = 49; `nil` quando desligado.
    public var codigoDaTecla: UInt32? {
        switch self {
        case .controleOpcaoI, .controleOpcaoComandoI: 34
        case .controleOpcaoEspaco: 49
        case .desligado: nil
        }
    }

    /// Carbon: `controlKey` 0x1000, `optionKey` 0x800, `cmdKey` 0x100.
    public var modificadores: UInt32 {
        switch self {
        case .controleOpcaoI, .controleOpcaoEspaco: 0x1800
        case .controleOpcaoComandoI: 0x1900
        case .desligado: 0
        }
    }
}

public enum TeclaDaIlha: Sendable { case enter, esc }

/// O primeiro cartão ainda sem desfecho na ordem da tela, na aba "Precisa de você".
public enum CartaoDoTopo: Equatable, Sendable {
    case troca
    case lembrete(TipoDeLembrete)
    case caixa(id: String, temRecomendacao: Bool)
    case pendencia(id: UUID, acoes: [Acao])
    case github(id: String)
}

/// O que o Enter ou o Esc fazem no cartão do topo.
public enum GestoDoTeclado: Equatable, Sendable {
    case trocar, dispensarTroca
    case confirmarLembrete(TipoDeLembrete), adiarLembrete(TipoDeLembrete)
    case aceitarRecomendacao(id: String)
    case agir(Acao, pendencia: UUID)
    case abrirGitHub(id: String), dispensarGitHub(id: String)
    case fecharIlha, nada
    /// Outro controle tem o foco: a tecla segue para ele.
    case repassar
}

public func cartaoDoTopo(
    temSugestao: Bool, lembretes: [TipoDeLembrete], caixa: [CartaoDaCaixa], respondidos: Set<String>,
    itens: [Caixa.Item], github: [AvisoDoGitHub]
) -> CartaoDoTopo? {
    if temSugestao { return .troca }
    if let l = lembretes.first { return .lembrete(l) }
    if let c = caixa.first(where: { !respondidos.contains($0.id) }) {
        return .caixa(id: c.id, temRecomendacao: respostaDaRecomendacao(c) != nil)
    }
    if let i = itens.first(where: { $0.desfecho == nil }) {
        return .pendencia(id: i.id, acoes: cartao(de: i.pendencia).acoes)
    }
    if let g = github.first { return .github(id: g.id) }
    return nil
}

/// Com `controleComFoco` (botão, por exemplo, focado pelo teclado), o Enter vai ao controle e o Esc só
/// fecha a ilha: nunca decide o cartão do topo.
public func gesto(
    para tecla: TeclaDaIlha, em topo: CartaoDoTopo?, controleComFoco: Bool = false
) -> GestoDoTeclado {
    let enter = tecla == .enter
    if controleComFoco { return enter ? .repassar : .fecharIlha }
    guard let topo else { return enter ? .nada : .fecharIlha }
    switch topo {
    case .troca:
        return enter ? .trocar : .dispensarTroca
    case .lembrete(let tipo):
        return enter ? .confirmarLembrete(tipo) : .adiarLembrete(tipo)
    case .caixa(let id, let temRecomendacao):
        if enter { return temRecomendacao ? .aceitarRecomendacao(id: id) : .nada }
        return .fecharIlha
    case .pendencia(let id, let acoes):
        if acoes.contains(.permitir) { return .agir(enter ? .permitir : .negar, pendencia: id) }
        if acoes.contains(.responder) { return enter ? .nada : .fecharIlha }
        if acoes.contains(.dispensar) { return .agir(enter ? .abrirNoClaude : .dispensar, pendencia: id) }
        return enter ? .nada : .fecharIlha
    case .github(let id):
        return enter ? .abrirGitHub(id: id) : .dispensarGitHub(id: id)
    }
}
