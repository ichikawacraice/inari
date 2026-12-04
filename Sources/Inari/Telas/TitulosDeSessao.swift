import Foundation
import InariNucleo

/// Cache do título das sessões: o cartão pede no `body`, e ler a pasta a cada quadro seria caro.
/// Validade curta para pegar o título que o app dá à sessão depois do primeiro aviso.
@MainActor
final class TitulosDeSessao {
    static let compartilhado = TitulosDeSessao(raiz: PastaDoApp(raiz: PastaDoApp.padrao).sessoes)

    private static let validade: TimeInterval = 30

    private let raiz: URL
    private var lidos: [String: (titulo: String?, em: Date)] = [:]

    init(raiz: URL) {
        self.raiz = raiz
    }

    func titulo(de p: Pendencia) -> String? {
        switch p.produto {
        case .claude: return titulo(de: p.sessaoDoApp)
        case .codex: return tituloDoCodex(p.sessao)
        }
    }

    /// Codex: `thread_name` no `session_index.jsonl` (INA-F41), com a mesma validade.
    private func tituloDoCodex(_ id: String) -> String? {
        let chave = "codex:" + id
        if let lido = lidos[chave], Date().timeIntervalSince(lido.em) < Self.validade { return lido.titulo }
        let titulo = tituloDaSessaoDoCodex(id, indice: PastaDoCodex.indiceDeSessoes)
        lidos[chave] = (titulo, Date())
        return titulo
    }

    func titulo(de sessaoDoApp: String?) -> String? {
        guard let sessaoDoApp else { return nil }
        if let lido = lidos[sessaoDoApp], Date().timeIntervalSince(lido.em) < Self.validade { return lido.titulo }
        let titulo = tituloDaSessao(sessaoDoApp, em: raiz)
        lidos[sessaoDoApp] = (titulo, Date())
        return titulo
    }
}
