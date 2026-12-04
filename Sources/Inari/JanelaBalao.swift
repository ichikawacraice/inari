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
    private let abrirPainel: () -> Void
    private var estado: EstadoDoBalao
    private var temporizador: Task<Void, Never>?
    private var avisoMostrado: String?
    private var avisoNaTela = false

    init(
        modelo: ModeloDoApp, painelVisivel: @escaping () -> Bool, ancora: @escaping () -> NSRect?,
        abrirPainel: @escaping () -> Void
    ) {
        self.modelo = modelo
        self.painelVisivel = painelVisivel
        self.ancora = ancora
        self.abrirPainel = abrirPainel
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
        observarAviso()
    }

    override var canBecomeKey: Bool { false }

    func esconder() {
        temporizador?.cancel()
        avisoNaTela = false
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

    /// Reage a cada aviso de cota novo e se rearma.
    private func observarAviso() {
        let aviso = withObservationTracking {
            modelo.contas.aviso
        } onChange: { [weak self] in
            Task { @MainActor in self?.observarAviso() }
        }
        guard aviso != avisoMostrado else { return }
        avisoMostrado = aviso
        if let aviso { mostrarAviso(aviso) }
    }

    /// Balão de uma linha, só sem pendência no balão e com o painel fechado; some em 8 s; o clique abre a aba Contas.
    func mostrarAviso(_ texto: String) {
        guard estado.mostrado == nil, !painelVisivel() else { return }
        let vista = AvisoVista(texto: texto, largura: Self.largura) { [weak self] in
            guard let self else { return }
            modelo.aba = .contas
            esconder()
            abrirPainel()
        }
        let hospedeiro = NSHostingView(rootView: vista)
        hospedeiro.wantsLayer = true
        hospedeiro.layer?.cornerRadius = 14
        hospedeiro.layer?.masksToBounds = true
        let tamanho = hospedeiro.fittingSize
        hospedeiro.frame = NSRect(origin: .zero, size: tamanho)
        contentView = hospedeiro
        posicionar(tamanho)
        avisoNaTela = true
        aparecer()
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

        posicionar(tamanho)
        aparecer()
    }

    private func posicionar(_ tamanho: NSSize) {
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
    }

    private func aparecer() {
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

private struct AvisoVista: View {
    let texto: String
    let largura: CGFloat
    let aoClicar: () -> Void

    var body: some View {
        Button(action: aoClicar) {
            Text(texto)
                .font(.callout)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .padding(12)
        .frame(width: largura)
        .background(Color.black)
        .preferredColorScheme(.dark)
    }
}
