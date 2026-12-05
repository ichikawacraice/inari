import AppKit
import InariNucleo
import SwiftUI

/// Janela comum do macOS com as configurações. Fechar só esconde: há uma instância só.
@MainActor
final class JanelaDeConfiguracoes {
    private let janela: NSWindow
    private let selecao = SelecaoDeConfiguracao.compartilhada

    init(modelo: ModeloDoApp) {
        janela = JanelaComAtalhoDeSair(
            contentRect: NSRect(x: 0, y: 0, width: 720, height: 480),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: false)
        acompanharTitulo()
        janela.minSize = NSSize(width: 640, height: 420)
        janela.isReleasedWhenClosed = false
        janela.contentView = NSHostingView(rootView: ComIdioma { [selecao] in ConfiguracoesView(modelo: modelo, selecao: selecao) })
        if !janela.setFrameUsingName("inari.configuracoes") { janela.center() }
        janela.setFrameAutosaveName("inari.configuracoes")
    }

    /// O título segue o idioma: relido a cada troca.
    private func acompanharTitulo() {
        janela.title = withObservationTracking {
            tr("Configurações do Inari", "Inari Settings")
        } onChange: { [weak self] in
            Task { @MainActor in self?.acompanharTitulo() }
        }
    }

    /// Cria na primeira vez, ativa o app (segue `.accessory`) e traz a janela para a frente; `secao` seleciona.
    func abrir(secao: String? = nil) {
        if let secao, Catalogo.secoes.contains(where: { $0.id == secao }) { selecao.secao = secao }
        NSApp.activate()
        janela.makeKeyAndOrderFront(nil)
    }
}

/// O app não tem barra de menus: ⌘Q com a janela na frente sai do Inari (a saída espera uma troca de conta em curso).
private final class JanelaComAtalhoDeSair: NSWindow {
    override func performKeyEquivalent(with evento: NSEvent) -> Bool {
        if evento.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
            evento.charactersIgnoringModifiers == "q"
        {
            NSApp.terminate(nil)
            return true
        }
        return super.performKeyEquivalent(with: evento)
    }
}
