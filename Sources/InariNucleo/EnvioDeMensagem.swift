import Foundation
import Synchronization

/// Como terminou a tentativa de mandar uma mensagem a uma sessão do app do Claude.
/// `ocupado`: o operador estava digitando no Claude e não parou a tempo.
public enum ResultadoDoEnvio: Sendable, Equatable {
    case enviou, semPermissao, naoAchou, rascunho, sessaoInvalida, ocupado
    /// Apertou Enviar, mas não deu para confirmar que saiu.
    case semConfirmacao
}

/// Quem sabe mandar texto a uma sessão (o app implementa pela Acessibilidade).
public protocol EnviaMensagem: Sendable {
    func enviar(_ texto: String, para sessaoDoApp: String) async -> ResultadoDoEnvio
    /// Envia só se `condicao` ainda valer na hora do envio; `nil` = não enviou porque ela caiu (A2-5).
    func enviar(_ texto: String, para sessaoDoApp: String, se condicao: @escaping @Sendable () async -> Bool) async
        -> ResultadoDoEnvio?
}

extension EnviaMensagem {
    public func enviar(
        _ texto: String, para sessaoDoApp: String, se condicao: @escaping @Sendable () async -> Bool
    ) async -> ResultadoDoEnvio? {
        guard await condicao() else { return nil }
        return await enviar(texto, para: sessaoDoApp)
    }
}

public let tituloDoCampoDeMensagem = "Prompt"
public let titulosDoBotaoEnviar: Set<String> = ["Enviar", "Send"]

private func sessaoDoAppValida(_ id: String) -> Bool {
    id.wholeMatch(of: /local_[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/) != nil
}

/// Deep link da sessão; só para id no formato `local_<uuid>`.
public func linkSeguroDaSessao(_ sessaoDoApp: String) -> URL? {
    guard sessaoDoAppValida(sessaoDoApp) else { return nil }
    return URL(string: "claude://claude.ai/epitaxy/\(sessaoDoApp)")
}

/// A URL da tela é exatamente a conversa da sessão-alvo.
public func mostraSessao(urlDaTela: String, sessaoDoApp: String) -> Bool {
    guard sessaoDoAppValida(sessaoDoApp), let url = URL(string: urlDaTela) else { return false }
    return url.scheme == "https" && url.host == "claude.ai" && url.path == "/epitaxy/\(sessaoDoApp)"
}

/// Campo sem rascunho: vazio depois de tirar espaços e quebras de linha.
public func campoVazio(_ valor: String) -> Bool {
    valor.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
}

/// Link para reabrir a conversa que estava na tela; só `https://claude.ai/epitaxy/<id válido>`.
public func linkDeVolta(urlDaTela: String) -> URL? {
    guard let url = URL(string: urlDaTela), url.scheme == "https", url.host == "claude.ai" else { return nil }
    let prefixo = "/epitaxy/"
    guard url.path.hasPrefix(prefixo) else { return nil }
    return linkSeguroDaSessao(String(url.path.dropFirst(prefixo.count)))
}

/// Envia um de cada vez, na ordem de chegada: o segundo só começa quando o primeiro termina.
public final class EnvioEmSerie: EnviaMensagem {
    private let base: any EnviaMensagem
    private let anterior = Mutex<Task<Void, Never>?>(nil)

    public init(_ base: any EnviaMensagem) {
        self.base = base
    }

    public func enviar(_ texto: String, para sessaoDoApp: String) async -> ResultadoDoEnvio {
        await enviar(texto, para: sessaoDoApp, se: { true }) ?? .naoAchou // `{ true }` nunca devolve `nil`
    }

    /// A condição é conferida na saída da fila, depois do envio anterior: um envio automático que esperou atrás
    /// de uma resposta manual não sai se o ajuste foi desligado nesse meio-tempo (A2-5).
    public func enviar(
        _ texto: String, para sessaoDoApp: String, se condicao: @escaping @Sendable () async -> Bool
    ) async -> ResultadoDoEnvio? {
        let base = base
        let tarefa: Task<ResultadoDoEnvio?, Never> = anterior.withLock { ultima in
            let espera = ultima
            let nova = Task { () -> ResultadoDoEnvio? in
                await espera?.value
                guard await condicao() else { return nil }
                return await base.enviar(texto, para: sessaoDoApp)
            }
            ultima = Task { _ = await nova.value }
            return nova
        }
        return await tarefa.value
    }
}

/// Motivo da falha para mostrar no cartão; `nil` quando enviou.
public func mensagemDoEnvio(_ r: ResultadoDoEnvio) -> String? {
    switch r {
    case .enviou: nil
    case .semPermissao: tr("Sem permissão de Acessibilidade: responda no app.", "No Accessibility permission: reply in the app.")
    case .rascunho: tr("Há um rascunho na sessão: responda no app.", "There is a draft in the session: reply in the app.")
    case .ocupado: tr("Você estava digitando no Claude: tente de novo.", "You were typing in Claude: try again.")
    case .naoAchou: tr("Não achei a sessão no app: responda por lá.", "Could not find the session in the app: reply there.")
    case .sessaoInvalida: tr("Esta sessão não aceita resposta pela ilha.", "This session does not accept replies from the island.")
    case .semConfirmacao: tr("Enviei, mas não consegui confirmar: confira no app.", "Sent, but could not confirm: check the app.")
    }
}
