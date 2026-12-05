import Foundation

/// Texto da pílula recolhida: descreve o cartão em que o Enter age (`cartaoDoTopo`), no formato
/// `<o que> · <de onde>`. `nil` quando não há nada na tela.
public func tituloDaPilula(
    temSugestao: Bool, lembretes: [TipoDeLembrete], caixa: [CartaoDaCaixa], respondidos: Set<String>,
    itens: [Caixa.Item], github: [AvisoDoGitHub], tituloDaSessao: (Pendencia) -> String?
) -> String? {
    guard let topo = cartaoDoTopo(
        temSugestao: temSugestao, lembretes: lembretes, caixa: caixa, respondidos: respondidos,
        itens: itens, github: github)
    else { return nil }
    switch topo {
    case .troca:
        return tr("Trocar de conta", "Switch account")
    case .lembrete(let tipo):
        return tipo.titulo
    case .caixa(let id, _):
        guard let c = caixa.first(where: { $0.id == id }) else { return nil }
        return [c.titulo, c.projeto].compactMap { $0 }.joined(separator: " · ")
    case .github(let id):
        guard let g = github.first(where: { $0.id == id }) else { return nil }
        return "\(g.titulo) · \(g.repositorio)"
    case .pendencia(let id, _):
        guard let p = itens.first(where: { $0.id == id })?.pendencia else { return nil }
        if p.tipo == .sessaoSugerida {
            return tr("Sessão sugerida", "Suggested session") + " · \(tituloDaProposta(p) ?? p.projeto)"
        }
        return "\(oQueDaPendencia(p)) · \(tituloDaSessao(p) ?? p.projeto)"
    }
}

private func oQueDaPendencia(_ p: Pendencia) -> String {
    let noApp = p.soltoNoApp ? tr(" no app", " in the app") : ""
    switch p.tipo {
    case .permissao:
        let ferramenta = p.evento.ferramenta.map { $0.components(separatedBy: "__").last ?? $0 } ?? tr("ferramenta", "tool")
        return tr("Permitir", "Allow") + " \(ferramenta)\(noApp)"
    case .pergunta: return tr("Pergunta", "Question") + noApp
    case .sessaoParada: return tr("Esperando você", "Waiting for you")
    case .turnoFalhou: return tr("O turno falhou", "The turn failed")
    case .sessaoSugerida: return tr("Sessão sugerida", "Suggested session")
    case .sessaoTravada: return tr("Sessão travada?", "Session stuck?")
    case .pedidoNoApp: return tr("Controle da tela no app", "Screen control in the app")
    }
}
