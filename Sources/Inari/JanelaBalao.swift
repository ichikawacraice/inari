import AppKit
import InariNucleo
import Observation
import SwiftUI

/// Aviso rápido sob o ícone quando surge uma pendência nova e o painel está fechado.
@MainActor
final class JanelaBalao: NSPanel {
    private static let largura: CGFloat = 360
    private let modelo: ModeloDoApp
    private let painelVisivel: () -> Bool
    private let ancora: () -> NSRect?
    private var conhecidas: Set<UUID> = []
    private var idMostrado: UUID?
    private var temporizador: Task<Void, Never>?

    init(modelo: ModeloDoApp, painelVisivel: @escaping () -> Bool, ancora: @escaping () -> NSRect?) {
        self.modelo = modelo
        self.painelVisivel = painelVisivel
        self.ancora = ancora
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: Self.largura, height: 120),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: true)
        level = .statusBar
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        conhecidas = Set(modelo.pendencias.map(\.id))
        observar()
    }

    override var canBecomeKey: Bool { false }

    func esconder() {
        temporizador?.cancel()
        idMostrado = nil
        orderOut(nil)
    }

    /// Reage a cada mudança da lista e se rearma.
    private func observar() {
        let lista = withObservationTracking {
            modelo.pendencias
        } onChange: { [weak self] in
            Task { @MainActor in self?.observar() }
        }
        reagir(a: lista)
    }

    private func reagir(a lista: [Pendencia]) {
        let ids = Set(lista.map(\.id))
        let nova = lista.last { !conhecidas.contains($0.id) }
        conhecidas = ids
        if let idMostrado, !ids.contains(idMostrado) { esconder() }
        if let nova, !painelVisivel() { mostrar(nova) }
    }

    private func mostrar(_ p: Pendencia) {
        idMostrado = p.id
        let vista = CartaoView(pendencia: p) { [weak self] acao, escolhas in
            guard let self else { return }
            modelo.agir(acao, em: p, escolhas: escolhas)
            esconder()
        }
        .frame(width: Self.largura)
        .padding(6)
        .background(Color.black)
        .preferredColorScheme(.dark)
        let hospedeiro = NSHostingView(rootView: vista)
        hospedeiro.wantsLayer = true
        hospedeiro.layer?.cornerRadius = 14
        hospedeiro.layer?.masksToBounds = true
        let tamanho = hospedeiro.fittingSize
        hospedeiro.frame = NSRect(origin: .zero, size: tamanho)
        contentView = hospedeiro

        var origem = NSPoint(x: 100, y: 100)
        if let icone = ancora() {
            origem = NSPoint(x: icone.midX - tamanho.width / 2, y: icone.minY - tamanho.height - 6)
            if let tela = NSScreen.screens.first(where: { $0.frame.contains(NSPoint(x: icone.midX, y: icone.midY)) })
                ?? NSScreen.main
            {
                origem.x = min(max(origem.x, tela.visibleFrame.minX + 8), tela.visibleFrame.maxX - tamanho.width - 8)
            }
        }
        setFrame(NSRect(origin: origem, size: tamanho), display: true)
        let semAnimacao = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if semAnimacao {
            alphaValue = 1
            orderFrontRegardless()
        } else {
            alphaValue = 0
            orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { $0.duration = 0.2; self.animator().alphaValue = 1 }
        }
        temporizador?.cancel()
        temporizador = Task { [weak self] in
            try? await Task.sleep(for: .seconds(8))
            if Task.isCancelled { return }
            self?.esconder()
        }
    }
}
