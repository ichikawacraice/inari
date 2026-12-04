import AppKit
import SwiftUI

@MainActor
final class JanelaPainel: NSPanel {
    private static let tamanho = NSSize(width: 520, height: 360)
    private var monitorDeCliques: Any?
    private let modelo: ModeloDoApp

    init(modelo: ModeloDoApp) {
        self.modelo = modelo
        super.init(
            contentRect: NSRect(origin: .zero, size: Self.tamanho),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: true)
        level = .statusBar
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let recipiente = NSView(frame: NSRect(origin: .zero, size: Self.tamanho))
        recipiente.wantsLayer = true
        recipiente.layer?.backgroundColor = NSColor.black.cgColor
        recipiente.layer?.cornerRadius = 16
        recipiente.layer?.masksToBounds = true
        let hospedeiro = NSHostingView(rootView: PainelView(modelo: modelo))
        hospedeiro.frame = recipiente.bounds
        hospedeiro.autoresizingMask = [.width, .height]
        recipiente.addSubview(hospedeiro)
        contentView = recipiente
    }

    override var canBecomeKey: Bool { true }

    override func cancelOperation(_ remetente: Any?) { fechar() }

    func alternar(ancoradaEm icone: NSRect) {
        if isVisible { fechar() } else { abrir(ancoradaEm: icone) }
    }

    private func abrir(ancoradaEm icone: NSRect) {
        var x = icone.midX - Self.tamanho.width / 2
        let y = icone.minY - Self.tamanho.height - 6
        if let tela = NSScreen.screens.first(where: { $0.frame.contains(NSPoint(x: icone.midX, y: icone.midY)) })
            ?? NSScreen.main
        {
            x = min(max(x, tela.visibleFrame.minX + 8), tela.visibleFrame.maxX - Self.tamanho.width - 8)
        }
        setFrame(NSRect(origin: NSPoint(x: x, y: y), size: Self.tamanho), display: true)
        makeKeyAndOrderFront(nil)
        // Cliques fora do app. Cliques no próprio ícone chegam à ação do botão.
        monitorDeCliques = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) {
            [weak self] _ in
            Task { @MainActor in self?.fechar() }
        }
    }

    private func fechar() {
        if let monitorDeCliques { NSEvent.removeMonitor(monitorDeCliques) }
        monitorDeCliques = nil
        modelo.contas.cancelarTroca() // a caixa de confirmação não sobrevive ao painel fechado
        orderOut(nil)
    }

    override func resignKey() {
        super.resignKey()
        if isVisible { fechar() }
    }
}
