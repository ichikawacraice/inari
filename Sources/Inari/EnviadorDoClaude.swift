import AppKit
import ApplicationServices
import Foundation
import InariNucleo

/// Manda uma mensagem a uma sessão do app do Claude pela Acessibilidade (INA-F47).
/// Só deep link, `AXValue` no campo `Prompt` e `AXPress` no `Enviar`: nunca levanta, move nem redimensiona janela.
/// Só escreve com a URL da tela conferida como a da sessão-alvo e com o campo vazio.
struct EnviadorDoClaude: EnviaMensagem {
    func enviar(_ texto: String, para sessaoDoApp: String) async -> ResultadoDoEnvio {
        await Task.detached(priority: .userInitiated) {
            Self.enviarSincrono(texto, para: sessaoDoApp)
        }.value
    }

    private static let bundleDoClaude = "com.anthropic.claudefordesktop"

    private struct Tela {
        var url: String
        var campo: AXUIElement?
    }

    // MARK: - Varredura (fora do main actor: `AXUIElement` não é Sendable)

    private nonisolated static func enviarSincrono(_ texto: String, para sessaoDoApp: String) -> ResultadoDoEnvio {
        guard AXIsProcessTrusted() else { return .semPermissao }
        guard let link = linkSeguroDaSessao(sessaoDoApp) else { return .sessaoInvalida }
        // Logo depois da troca de conta o Claude está reabrindo: espera ele subir, sem abri-lo.
        let limiteDoApp = ContinuousClock.now + .seconds(20)
        var achado = NSRunningApplication.runningApplications(withBundleIdentifier: bundleDoClaude).first
        while achado == nil, ContinuousClock.now < limiteDoApp {
            Thread.sleep(forTimeInterval: 0.5)
            achado = NSRunningApplication.runningApplications(withBundleIdentifier: bundleDoClaude).first
        }
        guard let pid = achado?.processIdentifier else { return .naoAchou }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)

        let urlAntes = telas(app).first(where: { !$0.url.isEmpty })?.url ?? ""
        var voltar = linkDeVolta(urlDaTela: urlAntes)
        if mostraSessao(urlDaTela: urlAntes, sessaoDoApp: sessaoDoApp) { voltar = nil }

        NSWorkspace.shared.open(link)
        let resultado = escrever(texto, em: app, sessaoDoApp: sessaoDoApp)
        if let voltar { NSWorkspace.shared.open(voltar) }
        return resultado
    }

    private nonisolated static func escrever(_ texto: String, em app: AXUIElement, sessaoDoApp: String) -> ResultadoDoEnvio {
        var limite = ContinuousClock.now + .seconds(8)
        var campo: AXUIElement?
        while true {
            let achada = telas(app).first {
                mostraSessao(urlDaTela: $0.url, sessaoDoApp: sessaoDoApp) && $0.campo != nil
            }
            if let c = achada?.campo { campo = c; break }
            if ContinuousClock.now >= limite { return .naoAchou }
            Thread.sleep(forTimeInterval: 0.15)
        }
        guard let campo else { return .naoAchou }
        guard campoVazio(lerTexto(campo, kAXValueAttribute)) else { return .rascunho }
        guard AXUIElementSetAttributeValue(campo, kAXValueAttribute as CFString, texto as CFString) == .success else {
            return .naoAchou
        }

        limite = ContinuousClock.now + .seconds(2)
        var botao: AXUIElement?
        while true {
            botao = botaoEnviar(acima: campo)
            if botao != nil || ContinuousClock.now >= limite { break }
            Thread.sleep(forTimeInterval: 0.15)
        }
        guard let botao, AXUIElementPerformAction(botao, kAXPressAction as CFString) == .success else {
            // Não deixa a mensagem solta no campo.
            AXUIElementSetAttributeValue(campo, kAXValueAttribute as CFString, "" as CFString)
            return .naoAchou
        }

        limite = ContinuousClock.now + .seconds(2)
        while true {
            if campoVazio(lerTexto(campo, kAXValueAttribute)) { return .enviou }
            if ContinuousClock.now >= limite { return .naoAchou }
            Thread.sleep(forTimeInterval: 0.15)
        }
    }

    /// Uma entrada por janela: a URL da primeira `AXWebArea` e o campo `Prompt`.
    private nonisolated static func telas(_ app: AXUIElement) -> [Tela] {
        ((atributo(app, kAXWindowsAttribute) as? [AXUIElement]) ?? []).map { janela in
            var tela = Tela(url: "", campo: nil)
            percorrer(janela, profundidade: 0) { e, papel in
                if papel == "AXWebArea", tela.url.isEmpty { tela.url = lerTexto(e, "AXURL") }
                if papel == "AXTextArea", tela.campo == nil, lerTexto(e, kAXTitleAttribute) == tituloDoCampoDeMensagem {
                    tela.campo = e
                }
            }
            return tela
        }
    }

    /// Sobe até 6 pais do campo e procura o `AXButton` de enviar.
    private nonisolated static func botaoEnviar(acima campo: AXUIElement) -> AXUIElement? {
        var raiz = campo
        for _ in 0..<6 {
            guard let pai = atributo(raiz, kAXParentAttribute) else { break }
            raiz = pai as! AXUIElement  // swiftlint:disable:this force_cast
        }
        var achado: AXUIElement?
        percorrer(raiz, profundidade: 0) { e, papel in
            guard achado == nil, papel == "AXButton" else { return }
            if titulosDoBotaoEnviar.contains(lerTexto(e, kAXTitleAttribute))
                || titulosDoBotaoEnviar.contains(lerTexto(e, kAXDescriptionAttribute))
            {
                achado = e
            }
        }
        return achado
    }

    private nonisolated static func percorrer(
        _ e: AXUIElement, profundidade: Int, _ f: (AXUIElement, String) -> Void
    ) {
        f(e, lerTexto(e, kAXRoleAttribute))
        guard profundidade < 90, let filhos = atributo(e, kAXChildrenAttribute) as? [AXUIElement] else { return }
        for filho in filhos { percorrer(filho, profundidade: profundidade + 1, f) }
    }

    private nonisolated static func atributo(_ e: AXUIElement, _ nome: String) -> CFTypeRef? {
        var v: CFTypeRef?
        return AXUIElementCopyAttributeValue(e, nome as CFString, &v) == .success ? v : nil
    }

    /// `AXURL` volta como `URL` (CFURL), não `String`.
    private nonisolated static func lerTexto(_ e: AXUIElement, _ nome: String) -> String {
        let v = atributo(e, nome)
        if let url = v as? URL { return url.absoluteString }
        return (v as? String) ?? ""
    }
}
