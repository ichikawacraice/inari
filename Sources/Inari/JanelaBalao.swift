import AppKit
import InariNucleo
import Observation
import SwiftUI

/// Aviso rápido sob o ícone quando surge uma pendência nova e o painel está fechado.
/// Qual cartão mostrar é do núcleo (`EstadoDoBalao`): pedido aberto nunca é trocado sob o cursor.
@MainActor
final class JanelaBalao: NSPanel {
    private static let largura: CGFloat = 360
    private let modelo: ModeloDoApp
    private let painelVisivel: () -> Bool
    private let ancora: () -> NSRect?
    private var estado: EstadoDoBalao
    private var temporizador: Task<Void, Never>?

    init(modelo: ModeloDoApp, painelVisivel: @escaping () -> Bool, ancora: @escaping () -> NSRect?) {
        self.modelo = modelo
        self.painelVisivel = painelVisivel
        self.ancora = ancora
        self.estado = EstadoDoBalao(conhecidas: Set(modelo.pendencias.map(\.id)))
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
        observar()
    }

    override var canBecomeKey: Bool { false }

    func esconder() {
        temporizador?.cancel()
        estado.esconder()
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
        let mostradoAntes = estado.mostrado
        switch estado.reagir(a: lista, painelVisivel: painelVisivel(), agora: Date()) {
        case .nada: break
        case .esconder: esconder()
        case .mostrar(let p, let outras): mostrar(p, outras: outras, novo: p.id != mostradoAntes)
        }
    }

    private func mostrar(_ p: Pendencia, outras: Int, novo: Bool) {
        let vista = BalaoVista(pendencia: p, outras: outras, largura: Self.largura) { [weak self] acao, escolhas in
            guard let self else { return }
            // Trava de 500 ms depois de qualquer troca de conteúdo do balão.
            if modelo.agir(acao, em: p, escolhas: escolhas, mudouEm: estado.ultimaMudanca) { esconder() }
        }
        // Mesmo cartão (só o "+N" mudou): atualiza no lugar, sem perder as escolhas marcadas.
        if !novo, let atual = contentView as? NSHostingView<BalaoVista> {
            atual.rootView = vista
            let tamanho = atual.fittingSize
            let topo = frame.maxY
            setFrame(NSRect(x: frame.minX, y: topo - tamanho.height, width: tamanho.width, height: tamanho.height), display: true)
            return
        }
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

private struct BalaoVista: View {
    let pendencia: Pendencia
    let outras: Int
    let largura: CGFloat
    let aoAgir: (Acao, [String: [String]]) -> Void

    var body: some View {
        CartaoView(pendencia: pendencia, outras: outras, aoAgir: aoAgir)
            .id(pendencia.id)
            .frame(width: largura)
            .padding(6)
            .background(Color.black)
            .preferredColorScheme(.dark)
    }
}
