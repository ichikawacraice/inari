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
        return "Trocar de conta"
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
            return "Sessão sugerida · \(tituloDaProposta(p) ?? p.projeto)"
        }
        return "\(oQueDaPendencia(p)) · \(tituloDaSessao(p) ?? p.projeto)"
    }
}

private func oQueDaPendencia(_ p: Pendencia) -> String {
    let noApp = p.soltoNoApp ? " no app" : ""
    switch p.tipo {
    case .permissao:
        let ferramenta = p.evento.ferramenta.map { $0.components(separatedBy: "__").last ?? $0 } ?? "ferramenta"
        return "Permitir \(ferramenta)\(noApp)"
    case .pergunta: return "Pergunta\(noApp)"
    case .sessaoParada: return "Esperando você"
    case .turnoFalhou: return "O turno falhou"
    case .sessaoSugerida: return "Sessão sugerida"
    case .sessaoTravada: return "Sessão travada?"
    }
}
