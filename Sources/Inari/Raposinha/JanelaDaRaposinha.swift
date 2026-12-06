import AppKit
import InariNucleo
import SwiftUI

/// A raposinha solta na tela (INA-F80): sem moldura, transparente, acima de tudo, em todos os espaços, arrastável.
/// Desenha a mesma `RaposinhaView` no mesmo humor; enquanto ela existe, a ilha não desenha a sua (uma vista por vez).
@MainActor
final class JanelaDaRaposinha: NSPanel {
    /// Lado da raposinha e folga em volta, para o movimento e os efeitos não cortarem.
    static let lado: CGFloat = 120
    static let folga: CGFloat = 14
    static var tamanho: CGSize { CGSize(width: lado + 2 * folga, height: lado + 2 * folga) }

    private let modelo: ModeloDoApp
    private var observadorDeTelas: NSObjectProtocol?

    init(modelo: ModeloDoApp) {
        self.modelo = modelo
        super.init(
            contentRect: NSRect(origin: .zero, size: Self.tamanho),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: true)
        level = .statusBar
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]

        let vista = RaposinhaSoltaView(modelo: modelo)
        let hospedeiro = HospedeiroArrastavel(rootView: ComIdioma { vista })
        hospedeiro.sizingOptions = []
        hospedeiro.aoComecar = { [weak self] in self?.modelo.humor.arrastoComecou(em: Date()) }
        hospedeiro.aoSoltar = { [weak self] in
            self?.guardarPosicao()
            self?.modelo.humor.arrastoTerminou(em: Date())
        }
        contentView = hospedeiro

        observadorDeTelas = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.posicionar() }
        }
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func mostrar() {
        posicionar()
        orderFrontRegardless()
    }

    /// Fecha de vez: tira a vista para as tasks da raposinha pararem (escondida ela seguiria dirigindo o humor).
    func fechar() {
        if let observadorDeTelas { NotificationCenter.default.removeObserver(observadorDeTelas) }
        observadorDeTelas = nil
        orderOut(nil)
        contentView = nil
    }

    private func posicionar() {
        let telas = NSScreen.screens.map(\.visibleFrame)
        let origem = PosicaoDaRaposinhaSolta.origem(
            guardada: modelo.ajustes.posicaoDaRaposinha, tamanho: Self.tamanho,
            telas: telas, principal: NSScreen.main?.visibleFrame)
        setFrameOrigin(origem)
    }

    private func guardarPosicao() {
        let nova = PontoNaTela(x: frame.origin.x, y: frame.origin.y)
        if modelo.ajustes.posicaoDaRaposinha != nova { modelo.ajustes.posicaoDaRaposinha = nova }
    }
}

/// Arrasta a janela por qualquer ponto; o clique não chega à raposinha (não abre a ilha nem faz carinho).
private final class HospedeiroArrastavel<Conteudo: View>: NSHostingView<Conteudo> {
    var aoComecar: () -> Void = {}
    var aoSoltar: () -> Void = {}
    private var pontoInicial: NSPoint = .zero
    private var origemInicial: NSPoint = .zero
    private var arrastou = false
    /// Abaixo disto é clique, não arrasto (em pontos).
    private static var limiar: CGFloat { 3 }

    override func hitTest(_ ponto: NSPoint) -> NSView? { frame.contains(ponto) ? self : nil }
    override func acceptsFirstMouse(for evento: NSEvent?) -> Bool { true }

    override func mouseDown(with evento: NSEvent) {
        pontoInicial = NSEvent.mouseLocation
        origemInicial = window?.frame.origin ?? .zero
        arrastou = false
    }

    override func mouseDragged(with evento: NSEvent) {
        let agora = NSEvent.mouseLocation
        let dx = agora.x - pontoInicial.x
        let dy = agora.y - pontoInicial.y
        if !arrastou {
            guard hypot(dx, dy) > Self.limiar else { return }
            arrastou = true
            aoComecar()
        }
        window?.setFrameOrigin(NSPoint(x: origemInicial.x + dx, y: origemInicial.y + dy))
    }

    override func mouseUp(with evento: NSEvent) {
        guard arrastou else { return }
        arrastou = false
        aoSoltar()
    }
}

private struct RaposinhaSoltaView: View {
    @Bindable var modelo: ModeloDoApp

    var body: some View {
        RaposinhaView(humor: $modelo.humor, quieta: modelo.reuniao != nil)
            .allowsHitTesting(false)
            .frame(width: JanelaDaRaposinha.lado, height: JanelaDaRaposinha.lado)
            .padding(JanelaDaRaposinha.folga)
            .accessibilityHidden(true)
    }
}
