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

    /// Espera o operador parar de digitar no Claude até este tempo; depois, `.ocupado`.
    private static let esperaPeloOperador: Duration = .seconds(30)

    /// Uma `AXWebArea` (a conversa de uma janela) e a URL dela.
    private struct Tela {
        var url: String
        var area: AXUIElement
    }

    // MARK: - Varredura (fora do main actor: `AXUIElement` não é Sendable)

    private nonisolated static func enviarSincrono(_ texto: String, para sessaoDoApp: String) -> ResultadoDoEnvio {
        TravaDoClaude.trava.lock()
        defer { TravaDoClaude.trava.unlock() }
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

        let limiteDoOperador = ContinuousClock.now + esperaPeloOperador
        while !operadorLivre() {
            if ContinuousClock.now >= limiteDoOperador { return .ocupado }
            Thread.sleep(forTimeInterval: 0.5)
        }

        let urlAntes = telas(app).first(where: { linkDeVolta(urlDaTela: $0.url) != nil })?.url ?? ""
        var voltar = linkDeVolta(urlDaTela: urlAntes)
        if mostraSessao(urlDaTela: urlAntes, sessaoDoApp: sessaoDoApp) { voltar = nil }

        abrirSemTrazerParaFrente(link)
        let resultado = escrever(texto, em: app, sessaoDoApp: sessaoDoApp)
        if let voltar { abrirSemTrazerParaFrente(voltar) }
        return resultado
    }

    /// `NSWorkspace.open(_:)` ativa o app por padrão; o envio não pode tirar o foco do operador.
    private nonisolated static func abrirSemTrazerParaFrente(_ url: URL) {
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        NSWorkspace.shared.open(url, configuration: config, completionHandler: nil)
    }

    private nonisolated static func escrever(_ texto: String, em app: AXUIElement, sessaoDoApp: String) -> ResultadoDoEnvio {
        var limite = ContinuousClock.now + .seconds(8)
        var achado: (area: AXUIElement, campo: AXUIElement)?
        while true {
            // O campo tem de estar dentro da conversa conferida, e ser o único ali.
            let areas = telas(app).filter { mostraSessao(urlDaTela: $0.url, sessaoDoApp: sessaoDoApp) }
            if areas.count == 1 {
                let campos = camposDeMensagem(em: areas[0].area)
                if campos.count == 1 { achado = (areas[0].area, campos[0]); break }
            }
            if ContinuousClock.now >= limite { return .naoAchou }
            Thread.sleep(forTimeInterval: 0.15)
        }
        guard let (area, campo) = achado else { return .naoAchou }
        guard campoVazio(lerTexto(campo, kAXValueAttribute)) else { return .rascunho }
        guard operadorLivre() else { return .ocupado }
        guard AXUIElementSetAttributeValue(campo, kAXValueAttribute as CFString, texto as CFString) == .success else {
            return .naoAchou
        }

        limite = ContinuousClock.now + .seconds(2)
        var botao: AXUIElement?
        while true {
            botao = botaoEnviar(acima: campo, dentroDe: area)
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
            if ContinuousClock.now >= limite {
                // Não saiu: tira o nosso texto do campo, se ainda for só ele.
                if lerTexto(campo, kAXValueAttribute) == texto {
                    AXUIElementSetAttributeValue(campo, kAXValueAttribute as CFString, "" as CFString)
                }
                return .naoAchou
            }
            Thread.sleep(forTimeInterval: 0.15)
        }
    }

    /// O operador não está digitando no Claude (tecla há 5 s ou mais, ou outro app na frente).
    private nonisolated static func operadorLivre() -> Bool {
        let naFrente = NSWorkspace.shared.frontmostApplication?.bundleIdentifier == bundleDoClaude
        let segundos = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
        return podeEscreverAgora(claudeNaFrente: naFrente, segundosDesdeTecla: segundos)
    }

    /// Todas as `AXWebArea` de todas as janelas, com a URL de cada uma.
    private nonisolated static func telas(_ app: AXUIElement) -> [Tela] {
        var achadas: [Tela] = []
        for janela in (atributo(app, kAXWindowsAttribute) as? [AXUIElement]) ?? [] {
            percorrer(janela, profundidade: 0) { e, papel in
                if papel == "AXWebArea" { achadas.append(Tela(url: lerTexto(e, "AXURL"), area: e)) }
            }
        }
        return achadas
    }

    /// Os campos `Prompt` dentro de uma conversa.
    private nonisolated static func camposDeMensagem(em area: AXUIElement) -> [AXUIElement] {
        var campos: [AXUIElement] = []
        percorrer(area, profundidade: 0) { e, papel in
            if papel == "AXTextArea", lerTexto(e, kAXTitleAttribute) == tituloDoCampoDeMensagem { campos.append(e) }
        }
        return campos
    }

    /// Sobe até 6 pais do campo, sem passar da conversa, e procura o `AXButton` de enviar.
    private nonisolated static func botaoEnviar(acima campo: AXUIElement, dentroDe area: AXUIElement) -> AXUIElement? {
        var raiz = campo
        for _ in 0..<6 {
            if CFEqual(raiz, area) { break }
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
