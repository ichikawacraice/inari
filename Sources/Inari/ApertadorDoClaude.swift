import AppKit
import ApplicationServices
import Foundation
import InariNucleo

enum ResultadoDoAperto: Sendable {
    case apertou, naoAchou, semPermissao
}

/// Aperta os botões do cartão nativo "tarefa sugerida" no app do Claude pela Acessibilidade.
/// Nunca levanta, move nem redimensiona janela: só `AXPress` no botão achado, e só com exatamente 1 alvo.
enum ApertadorDoClaude {
    private static let bundleDoClaude = "com.anthropic.claudefordesktop"

    static var temPermissao: Bool { AXIsProcessTrusted() }

    static func pedirPermissao() {
        let opcoes = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opcoes)
    }

    static func apertar(_ botao: BotaoDoApp, titulo: String, prazo: Duration = .seconds(4)) async -> ResultadoDoAperto {
        guard temPermissao else { return .semPermissao }
        return await Task.detached(priority: .userInitiated) {
            apertarSincrono(botao, titulo: titulo, prazo: prazo)
        }.value
    }

    // MARK: - Varredura (fora do main actor: `AXUIElement` não é Sendable)

    private nonisolated static func apertarSincrono(
        _ botao: BotaoDoApp, titulo: String, prazo: Duration
    ) -> ResultadoDoAperto {
        guard let pid = NSRunningApplication.runningApplications(withBundleIdentifier: bundleDoClaude).first?
            .processIdentifier
        else { return .naoAchou }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        let limite = ContinuousClock.now + prazo
        while true {
            let alvos = alvosDoBotao(botao, titulo: titulo, app: app)
            if alvos.count == 1 {
                let r = AXUIElementPerformAction(alvos[0], kAXPressAction as CFString)
                return r == .success ? .apertou : .naoAchou
            }
            // 2+ alvos (título repetido) não melhora esperando; zero pode ser a árvore ainda subindo.
            if alvos.count > 1 || ContinuousClock.now >= limite { return .naoAchou }
            Thread.sleep(forTimeInterval: 0.15)
        }
    }

    private nonisolated static func alvosDoBotao(
        _ botao: BotaoDoApp, titulo: String, app: AXUIElement
    ) -> [AXUIElement] {
        var grupos: [AXUIElement] = []
        for janela in (atributo(app, kAXWindowsAttribute) as? [AXUIElement]) ?? [] {
            acharGrupos(janela, profundidade: 0, em: &grupos)
        }
        var alvos: [AXUIElement] = []
        for grupo in grupos {
            let filhos = (atributo(grupo, kAXChildrenAttribute) as? [AXUIElement]) ?? []
            let nos = filhos.map { NoDoApp(papel: texto($0, kAXRoleAttribute), titulo: texto($0, kAXTitleAttribute)) }
            // `localizarBotao` devolve nil com 0 ou 2+ alvos no grupo; 2+ alvos entre grupos somam aqui.
            if let i = localizarBotao(botao, titulo: titulo, em: nos) { alvos.append(filhos[i]) }
        }
        return alvos
    }

    private nonisolated static func acharGrupos(_ e: AXUIElement, profundidade: Int, em grupos: inout [AXUIElement]) {
        if texto(e, kAXRoleAttribute) == "AXGroup",
            texto(e, kAXTitleAttribute).range(of: tituloDoGrupoDeSugestoes, options: .regularExpression) != nil
        {
            grupos.append(e)
            return
        }
        guard profundidade < 80, let filhos = atributo(e, kAXChildrenAttribute) as? [AXUIElement] else { return }
        for filho in filhos { acharGrupos(filho, profundidade: profundidade + 1, em: &grupos) }
    }

    private nonisolated static func atributo(_ e: AXUIElement, _ nome: String) -> CFTypeRef? {
        var v: CFTypeRef?
        return AXUIElementCopyAttributeValue(e, nome as CFString, &v) == .success ? v : nil
    }

    private nonisolated static func texto(_ e: AXUIElement, _ nome: String) -> String {
        (atributo(e, nome) as? String) ?? ""
    }
}
