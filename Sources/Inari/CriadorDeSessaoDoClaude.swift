import AppKit
import ApplicationServices
import Foundation
import InariNucleo

/// Cria uma sessão nova no app do Claude, numa pasta, e manda o primeiro pedido pela Acessibilidade (INA-F57).
/// Só deep link, `AXPress` e `AXValue`: nunca levanta, move nem redimensiona janela.
/// Só escreve com a tela de sessão nova única, o seletor mostrando exatamente a pasta pedida e o `Prompt` vazio.
struct CriadorDeSessaoDoClaude: CriaSessao {
    func criar(_ texto: String, naPasta pasta: String) async -> ResultadoDoEnvio {
        await Task.detached(priority: .userInitiated) {
            Self.criarSincrono(texto, naPasta: pasta)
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

    private nonisolated static func criarSincrono(_ texto: String, naPasta pasta: String) -> ResultadoDoEnvio {
        TravaDoClaude.trava.lock()
        defer { TravaDoClaude.trava.unlock() }
        guard AXIsProcessTrusted() else { return .semPermissao }
        guard pasta.hasPrefix("/") else { return .sessaoInvalida }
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
        let voltar = linkDeVolta(urlDaTela: urlAntes)

        abrirSemTrazerParaFrente(linkDeSessaoNova)
        let resultado = escrever(texto, naPasta: pasta, em: app, pid: pid)
        if let voltar { abrirSemTrazerParaFrente(voltar) }
        return resultado
    }

    /// `NSWorkspace.open(_:)` ativa o app por padrão; a criação não pode tirar o foco do operador.
    private nonisolated static func abrirSemTrazerParaFrente(_ url: URL) {
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        NSWorkspace.shared.open(url, configuration: config, completionHandler: nil)
    }

    private nonisolated static func escrever(
        _ texto: String, naPasta pasta: String, em app: AXUIElement, pid: pid_t
    ) -> ResultadoDoEnvio {
        var limite = ContinuousClock.now + .seconds(8)
        var achado: (area: AXUIElement, seletor: AXUIElement, campo: AXUIElement)?
        while true {
            // Exatamente uma tela de sessão nova; nela, um seletor de pasta e um `Prompt`.
            let areas = telas(app).filter { $0.url == urlDaTelaDeSessaoNova }
            if areas.count == 1 {
                let seletores = seletoresDePasta(em: areas[0].area)
                let campos = camposDeMensagem(em: areas[0].area)
                if seletores.count == 1, campos.count == 1 { achado = (areas[0].area, seletores[0], campos[0]); break }
            }
            if ContinuousClock.now >= limite { return .naoAchou }
            Thread.sleep(forTimeInterval: 0.15)
        }
        guard let (area, seletor, campo) = achado else { return .naoAchou }

        let esperado = tituloDoSeletorDePasta(pasta, home: NSHomeDirectory())
        if lerTexto(seletor, kAXTitleAttribute) != esperado {
            // Rascunho: sai sem mexer no seletor.
            guard campoVazio(lerTexto(campo, kAXValueAttribute)) else { return .rascunho }
            guard operadorLivre() else { return .ocupado }
            guard escolherPasta(pasta, seletor: seletor, app: app, pid: pid) else { return .naoAchou }
            limite = ContinuousClock.now + .seconds(2)
            while lerTexto(seletor, kAXTitleAttribute) != esperado {
                if ContinuousClock.now >= limite { return .naoAchou }
                Thread.sleep(forTimeInterval: 0.15)
            }
        }

        guard campoVazio(lerTexto(campo, kAXValueAttribute)) else { return .rascunho }
        guard operadorLivre() else { return .ocupado }
        // A tela ainda é a de sessão nova (o app pode ter navegado durante a espera).
        guard lerTexto(area, "AXURL") == urlDaTelaDeSessaoNova else { return .naoAchou }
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
        guard let botao else {
            AXUIElementSetAttributeValue(campo, kAXValueAttribute as CFString, "" as CFString)
            return .naoAchou
        }

        // Prova de envio: uma tela passa a mostrar uma sessão que não estava aberta antes e nenhuma
        // tela de sessão nova ainda guarda o nosso texto. Campo vazio sozinho não basta.
        let sessoesAntes = Set(telas(app).filter { linkDeVolta(urlDaTela: $0.url) != nil }.map(\.url))
        guard AXUIElementPerformAction(botao, kAXPressAction as CFString) == .success else {
            AXUIElementSetAttributeValue(campo, kAXValueAttribute as CFString, "" as CFString)
            return .naoAchou
        }

        limite = ContinuousClock.now + .seconds(6)
        while true {
            let agora = telas(app)
            let sessaoNova = agora.contains {
                linkDeVolta(urlDaTela: $0.url) != nil && !sessoesAntes.contains($0.url)
            }
            let textoAindaNaTela = agora.filter { $0.url == urlDaTelaDeSessaoNova }.contains { tela in
                camposDeMensagem(em: tela.area).contains { lerTexto($0, kAXValueAttribute).contains(texto) }
            }
            if sessaoNova, !textoAindaNaTela { return .enviou }
            if ContinuousClock.now >= limite {
                // Só `.naoAchou` se o texto está intacto no campo (não saiu); senão pode ter saído.
                if lerTexto(campo, kAXValueAttribute) == texto {
                    AXUIElementSetAttributeValue(campo, kAXValueAttribute as CFString, "" as CFString)
                    return .naoAchou
                }
                return .semConfirmacao
            }
            Thread.sleep(forTimeInterval: 0.15)
        }
    }

    /// Abre o menu do seletor, aperta o item da pasta (só se for um único candidato) ou fecha o menu.
    private nonisolated static func escolherPasta(
        _ pasta: String, seletor: AXUIElement, app: AXUIElement, pid: pid_t
    ) -> Bool {
        guard AXUIElementPerformAction(seletor, kAXPressAction as CFString) == .success else { return false }
        let limite = ContinuousClock.now + .seconds(3)
        var itens: [(titulo: String, elemento: AXUIElement)] = []
        var indice: Int?
        while true {
            itens = itensDeMenu(app)
            if !itens.isEmpty {
                indice = itemDaPasta(pasta, em: itens.map(\.titulo), home: NSHomeDirectory())
                if indice != nil { break }
            }
            if ContinuousClock.now >= limite { break }
            Thread.sleep(forTimeInterval: 0.15)
        }
        guard let indice else {
            fecharMenu(seletor: seletor, app: app, pid: pid)
            return false
        }
        guard AXUIElementPerformAction(itens[indice].elemento, kAXPressAction as CFString) == .success else {
            fecharMenu(seletor: seletor, app: app, pid: pid)
            return false
        }
        return true
    }

    /// Cancela pela Acessibilidade; o Escape só vai se o menu de pastas ainda estiver aberto.
    private nonisolated static func fecharMenu(seletor: AXUIElement, app: AXUIElement, pid: pid_t) {
        AXUIElementPerformAction(seletor, kAXCancelAction as CFString)
        Thread.sleep(forTimeInterval: 0.2)
        guard !itensDeMenu(app).isEmpty else { return }
        let fonte = CGEventSource(stateID: .combinedSessionState)
        for baixo in [true, false] {
            CGEvent(keyboardEventSource: fonte, virtualKey: 53, keyDown: baixo)?.postToPid(pid)
        }
    }

    /// Os `AXMenuItem` com título de todas as janelas do app, na ordem de varredura.
    /// Só vale se o menu de pastas está aberto (algum item `Abrir uma pasta`); senão, `[]`.
    private nonisolated static func itensDeMenu(_ app: AXUIElement) -> [(titulo: String, elemento: AXUIElement)] {
        var achados: [(titulo: String, elemento: AXUIElement)] = []
        for janela in (atributo(app, kAXWindowsAttribute) as? [AXUIElement]) ?? [] {
            percorrer(janela, profundidade: 0) { e, papel in
                guard papel == "AXMenuItem" else { return }
                let titulo = lerTexto(e, kAXTitleAttribute)
                if !titulo.isEmpty { achados.append((titulo, e)) }
            }
        }
        return achados.contains { $0.titulo == "Abrir uma pasta" } ? achados : []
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

    private nonisolated static func seletoresDePasta(em area: AXUIElement) -> [AXUIElement] {
        var achados: [AXUIElement] = []
        percorrer(area, profundidade: 0) { e, papel in
            if papel == "AXPopUpButton", lerTexto(e, kAXTitleAttribute).hasPrefix(prefixoDoSeletorDePasta) {
                achados.append(e)
            }
        }
        return achados
    }

    private nonisolated static func camposDeMensagem(em area: AXUIElement) -> [AXUIElement] {
        var campos: [AXUIElement] = []
        percorrer(area, profundidade: 0) { e, papel in
            if papel == "AXTextArea", lerTexto(e, kAXTitleAttribute) == tituloDoCampoDeMensagem { campos.append(e) }
        }
        return campos
    }

    /// Sobe até 6 pais do campo, sem passar da tela, e procura o `AXButton` de enviar.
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
