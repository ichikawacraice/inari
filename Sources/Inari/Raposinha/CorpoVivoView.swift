import AppKit
import InariNucleo
import QuartzCore
import SwiftUI

/// A imagem da raposinha com o corpo vivo (respira, balança, inclina para o mouse).
///
/// Respiração e balanço são animações do Core Animation em laço: rodam no servidor de janelas
/// e não custam CPU do app. Só a atenção ao mouse passa pelo app, 10 vezes por segundo, e anima
/// com mola quando o alvo muda. Camadas aninhadas, todas presas embaixo no centro:
/// atenção (inclina + passo) › balanço lento › balanço rápido › respiração › imagem.
struct CorpoVivoView: NSViewRepresentable {
    let quadro: CGImage
    let reduzirMovimento: Bool
    /// Duração do dissolve entre quadros; 0 troca seco.
    let transicao: TimeInterval

    func makeNSView(context: Context) -> VistaDoCorpo { VistaDoCorpo() }

    func updateNSView(_ vista: VistaDoCorpo, context: Context) {
        vista.mostrar(quadro, transicao: transicao)
        vista.reduzirMovimento = reduzirMovimento
    }
}

final class VistaDoCorpo: NSView {
    private static let intervaloDoMouse: TimeInterval = 0.1
    /// Mudança mínima do alvo (−1…1) para disparar outra mola; evita tremer com o mouse parado.
    private static let mudancaMinima: Double = 0.03
    private static let quadrosDaRespiracao = 24
    private static let chave = "vivo"
    private static let chaveDaTransicao = "dissolve"

    private let atencao = CALayer()
    private let balancos = CorpoVivo.balancos.map { _ in CALayer() }
    private let respiracao = CALayer()
    private let imagem = CALayer()
    private var relogio: Timer?
    private var alvo: Double = 0
    private var observador: NSObjectProtocol?

    var reduzirMovimento = false {
        didSet { if reduzirMovimento != oldValue { reavaliar() } }
    }

    private var camadas: [CALayer] { [atencao] + balancos + [respiracao, imagem] }

    override init(frame: NSRect) {
        super.init(frame: frame)
        // Hospeda a camada (layer = antes de wantsLayer): o AppKit não mexe nas subcamadas.
        let raiz = CALayer()
        layer = raiz
        wantsLayer = true
        var mae = raiz
        for camada in camadas {
            camada.anchorPoint = CGPoint(x: 0.5, y: 0)
            mae.addSublayer(camada)
            mae = camada
        }
        imagem.contentsGravity = .resizeAspect
        imagem.minificationFilter = .trilinear
        imagem.magnificationFilter = .linear
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) não usado") }

    override func hitTest(_ ponto: NSPoint) -> NSView? { nil }

    func mostrar(_ quadro: CGImage, transicao: TimeInterval) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if transicao > 0, imagem.contents != nil {
            let fade = CATransition()
            fade.type = .fade
            fade.duration = transicao
            imagem.add(fade, forKey: Self.chaveDaTransicao)
        }
        imagem.contents = quadro
        CATransaction.commit()
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for camada in camadas {
            camada.bounds = CGRect(origin: .zero, size: bounds.size)
            camada.position = CGPoint(x: bounds.midX, y: 0)
        }
        CATransaction.commit()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        let escala = window?.backingScaleFactor ?? 2
        camadas.forEach { $0.contentsScale = escala }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let observador { NotificationCenter.default.removeObserver(observador) }
        observador = nil
        if let window {
            observador = NotificationCenter.default.addObserver(
                forName: NSWindow.didChangeOcclusionStateNotification, object: window, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.reavaliar() }
            }
        }
        reavaliar()
    }

    /// Liga ou desliga tudo: sem janela visível ou com "Reduzir movimento", nada se mexe.
    private func reavaliar() {
        let ligado = !reduzirMovimento && (window?.occlusionState.contains(.visible) ?? false)
        if ligado { ligar() } else { desligar() }
    }

    private func ligar() {
        if relogio == nil {
            let r = Timer(timeInterval: Self.intervaloDoMouse, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.olharParaOMouse() }
            }
            r.tolerance = Self.intervaloDoMouse / 2
            RunLoop.main.add(r, forMode: .common)
            relogio = r
        }
        if respiracao.animation(forKey: Self.chave) == nil { animarRespiracao() }
        for (camada, b) in zip(balancos, CorpoVivo.balancos) where camada.animation(forKey: Self.chave) == nil {
            animarBalanco(camada, periodo: b.periodo, graus: b.graus)
        }
    }

    private func desligar() {
        relogio?.invalidate()
        relogio = nil
        alvo = 0
        camadas.forEach { $0.removeAllAnimations() }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        atencao.transform = CATransform3DIdentity
        CATransaction.commit()
    }

    private func animarRespiracao() {
        let ys = CorpoVivo.quadrosDaRespiracao(Self.quadrosDaRespiracao)
        let a = CAKeyframeAnimation(keyPath: "transform")
        a.values = ys.map { y in
            let x = 1 + (y - 1) * CorpoVivo.respiracaoNaLargura
            return NSValue(caTransform3D: CATransform3DMakeScale(x, y, 1))
        }
        a.duration = CorpoVivo.cicloDaRespiracao
        a.repeatCount = .infinity
        a.isRemovedOnCompletion = false
        respiracao.add(a, forKey: Self.chave)
    }

    private func animarBalanco(_ camada: CALayer, periodo: TimeInterval, graus: Double) {
        let a = CABasicAnimation(keyPath: "transform.rotation.z")
        a.fromValue = -graus * .pi / 180
        a.toValue = graus * .pi / 180
        a.duration = periodo / 2
        a.autoreverses = true
        a.repeatCount = .infinity
        a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        // Começa do meio do vaivém, não do extremo, para não dar um tranco ao ligar.
        a.timeOffset = periodo / 4
        a.isRemovedOnCompletion = false
        camada.add(a, forKey: Self.chave)
    }

    private func olharParaOMouse() {
        guard let window else { return }
        let naTela = window.convertToScreen(convert(bounds, to: nil))
        let novo = CorpoVivo.atencao(mouseDX: Double(NSEvent.mouseLocation.x - naTela.midX))
        guard abs(novo - alvo) >= Self.mudancaMinima else { return }
        alvo = novo
        let passo = novo * CorpoVivo.passoMaximo * Double(bounds.width) / CorpoVivo.larguraDeReferencia
        var destino = CATransform3DMakeTranslation(passo, 0, 0)
        destino = CATransform3DRotate(destino, -novo * CorpoVivo.inclinacaoMaxima * .pi / 180, 0, 0, 1)

        let mola = CASpringAnimation(keyPath: "transform")
        mola.fromValue = NSValue(caTransform3D: (atencao.presentation() ?? atencao).transform)
        mola.toValue = NSValue(caTransform3D: destino)
        mola.stiffness = CorpoVivo.rigidezDaMola
        mola.damping = CorpoVivo.amortecimentoDaMola
        mola.duration = mola.settlingDuration
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        atencao.transform = destino
        CATransaction.commit()
        atencao.add(mola, forKey: Self.chave)
    }
}
