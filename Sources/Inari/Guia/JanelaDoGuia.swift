import AppKit
import InariNucleo
import SwiftUI

/// Janela do guia de primeira abertura (INA-F95). Cada abertura começa do passo 1; ao fechar, a tela sai da
/// janela (e para a releitura de hooks e permissões).
@MainActor
final class JanelaDoGuia: NSObject, NSWindowDelegate {
    static let tamanho = NSSize(width: 640, height: 540)

    private let janela: NSWindow
    private let modelo: ModeloDoApp

    init(modelo: ModeloDoApp) {
        self.modelo = modelo
        janela = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.tamanho),
            styleMask: [.titled, .closable], backing: .buffered, defer: true)
        super.init()
        janela.isReleasedWhenClosed = false
        janela.delegate = self
    }

    func abrir() {
        janela.title = tr("Bem-vindo ao Inari", "Welcome to Inari")
        let atalho = modelo.ajustes.atalho
        janela.contentView = NSHostingView(rootView: ComIdioma { [weak self] in
            GuiaView(
                atalho: atalho, permissoes: PermissoesDoSistema(),
                aoLigarReunioes: { self?.modelo.ajustes.reunioes = true },
                aoFechar: { self?.fechar() })
        })
        janela.center()
        NSApp.activate()
        janela.makeKeyAndOrderFront(nil)
    }

    func fechar() {
        janela.close()
    }

    func windowWillClose(_ notification: Notification) {
        janela.contentView = nil
    }
}
