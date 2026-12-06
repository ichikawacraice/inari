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
/// O acessório (recortado no apoio) e o efeito são filhos da respiração, acima da imagem: respiram e
/// balançam junto com ela (INA-F38). Entre os dois, a frente da pose (patas, teclado, objeto) volta por cima do
/// acessório (INA-F75).
struct CorpoVivoView: NSViewRepresentable {
    let quadro: CGImage
    /// Onde está a cabeça neste quadro; nil esconde o acessório.
    let ancora: AncoraDaCabeca?
    /// O look composto na vista atual e as peças dele: o puf só sai quando as peças mudam, não a vista.
    let acessorio: (imagem: CGImage, pecas: [Acessorio])?
    /// Pedaço do quadro que fica à frente do acessório (`FrenteDaPose`); nil sem nada à frente.
    let frente: CGImage?
    let efeito: (imagem: CGImage, tipo: Efeito, numero: Int)?
    let reduzirMovimento: Bool
    /// Duração do dissolve entre quadros; 0 troca seco.
    let transicao: TimeInterval

    func makeNSView(context: Context) -> VistaDoCorpo { VistaDoCorpo() }

    func updateNSView(_ vista: VistaDoCorpo, context: Context) {
        vista.reduzirMovimento = reduzirMovimento
        vista.mostrar(quadro, transicao: transicao)
        vista.vestir(acessorio?.imagem, pecas: acessorio?.pecas, ancora: ancora)
        vista.mostrarFrente(frente, transicao: transicao)
        vista.tocar(efeito)
    }
}

final class VistaDoCorpo: NSView {
    private static let intervaloDoMouse: TimeInterval = 0.1
    /// Mudança mínima do alvo (−1…1) para disparar outra mola; evita tremer com o mouse parado.
    private static let mudancaMinima: Double = 0.03
    private static let quadrosDaRespiracao = 24
    private static let chave = "vivo"
    private static let chaveDaTransicao = "dissolve"
    private static let chaveDoPuf = "puf"
    private static let chaveDaSaida = "saida"
    private static let chaveDoFade = "fade"
    private static let chaveDoEfeito = "efeito"

    /// Quadro de referência do kit: o apoio fica em 820 de 1024 (acessório não passa daí).
    private static let alturaDoApoio: CGFloat = 820.0 / 1024.0
    private static let fadeDoAcessorio: TimeInterval = 0.12
    private static let escalaDoPuf: CGFloat = 0.6
    private static let saidaDoAcessorio: TimeInterval = 0.2
    private static let duracaoDoEfeito: TimeInterval = 2.2
    private static let fimDoEfeito: TimeInterval = 0.5
    private static let escalaInicialDoEfeito: CGFloat = 0.5
    private static let subidaDoEfeito: CGFloat = 0.04
    private static let subidaDoCoracao: CGFloat = 0.10
    private static let limiteDaMola: TimeInterval = 1
    /// Centro da caixa alfa de cada efeito, em fração do quadro (y para baixo): o pivô do pop.
    private static let pivos: [Efeito: CGPoint] = [
        .lampada: CGPoint(x: 0.85, y: 0.30), .coracao: CGPoint(x: 0.85, y: 0.41),
        .estrelinhas: CGPoint(x: 0.49, y: 0.47), .confete: CGPoint(x: 0.49, y: 0.38),
        .interrogacao: CGPoint(x: 0.90, y: 0.36), .exclamacao: CGPoint(x: 0.90, y: 0.36),
        .nuvem: CGPoint(x: 0.84, y: 0.35), .sono: CGPoint(x: 0.85, y: 0.33),
        .notas: CGPoint(x: 0.86, y: 0.40), .cafe: CGPoint(x: 0.85, y: 0.40),
        .neve: CGPoint(x: 0.51, y: 0.35), .borboleta: CGPoint(x: 0.21, y: 0.19),
        .arcoIris: CGPoint(x: 0.49, y: 0.23), .brilho: CGPoint(x: 0.85, y: 0.33),
        .bolhasDeSabao: CGPoint(x: 0.82, y: 0.38), .petalasDeSakura: CGPoint(x: 0.50, y: 0.36),
        .folhasDeOutono: CGPoint(x: 0.51, y: 0.37), .chuvaDeCoracoes: CGPoint(x: 0.52, y: 0.37),
        .estrelaCadente: CGPoint(x: 0.53, y: 0.16), .reticencias: CGPoint(x: 0.85, y: 0.43),
        .bolhaDeSono: CGPoint(x: 0.60, y: 0.65), .luaCrescente: CGPoint(x: 0.50, y: 0.15),
        .fogosDeArtificio: CGPoint(x: 0.50, y: 0.14), .baloes: CGPoint(x: 0.86, y: 0.30),
    ]

    private let atencao = CALayer()
    private let balancos = CorpoVivo.balancos.map { _ in CALayer() }
    private let respiracao = CALayer()
    private let imagem = CALayer()
    /// Corta o acessório no apoio; o efeito fica fora do recorte.
    private let recorteDoAcessorio = CALayer()
    private let acessorio = CALayer()
    /// Mesmo quadro e geometria da imagem, só com os pixels da frente da pose.
    private let frente = CALayer()
    private let efeito = CALayer()
    private var acessorioAtual: CGImage?
    private var pecasAtuais: [Acessorio]?
    private var ancora: AncoraDaCabeca?
    private var centroDaCabeca = AncoraDaCabeca.neutra.centro
    private var ultimoEfeito: Int?
    private var pivoDoEfeito = CGPoint(x: 0.5, y: 0.5)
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
        for camada in [imagem, frente] {
            camada.contentsGravity = .resizeAspect
            camada.minificationFilter = .trilinear
            camada.magnificationFilter = .linear
        }
        respiracao.addSublayer(recorteDoAcessorio)
        respiracao.addSublayer(frente)
        respiracao.addSublayer(efeito)
        recorteDoAcessorio.masksToBounds = true
        recorteDoAcessorio.addSublayer(acessorio)
        acessorio.opacity = 0
        efeito.opacity = 0
        for camada in [acessorio, efeito] {
            camada.minificationFilter = .trilinear
            camada.magnificationFilter = .linear
        }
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
        frente.frame = imagem.frame
        ajustarGeometriaDoAcessorioEDoEfeito()
        if let ancora { acessorio.transform = transformacao(ancora) }
        CATransaction.commit()
    }

    /// Lado do quadrado onde a imagem aparece (a imagem é `resizeAspect`, centrada).
    private var lado: CGFloat { min(bounds.width, bounds.height) }

    /// Posiciona recorte, acessório e efeito sobre o quadrado da imagem. Chamar dentro de transação sem ações.
    private func ajustarGeometriaDoAcessorioEDoEfeito() {
        let l = lado
        let origem = CGPoint(x: (bounds.width - l) / 2, y: (bounds.height - l) / 2)
        let alturaDoRecorte = l * Self.alturaDoApoio
        recorteDoAcessorio.frame = CGRect(
            x: origem.x, y: origem.y + l - alturaDoRecorte, width: l, height: alturaDoRecorte)
        // Dentro do recorte (y para cima): o quadro inteiro, preso em cima.
        acessorio.bounds = CGRect(x: 0, y: 0, width: l, height: l)
        acessorio.anchorPoint = CGPoint(x: centroDaCabeca.x, y: 1 - centroDaCabeca.y)
        acessorio.position = CGPoint(
            x: centroDaCabeca.x * l, y: alturaDoRecorte - l + (1 - centroDaCabeca.y) * l)
        efeito.bounds = CGRect(x: 0, y: 0, width: l, height: l)
        efeito.anchorPoint = CGPoint(x: pivoDoEfeito.x, y: 1 - pivoDoEfeito.y)
        efeito.position = CGPoint(x: origem.x + pivoDoEfeito.x * l, y: origem.y + (1 - pivoDoEfeito.y) * l)
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        let escala = window?.backingScaleFactor ?? 2
        (camadas + [acessorio, frente, efeito]).forEach { $0.contentsScale = escala }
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

    /// Troca a frente junto com o quadro, com o mesmo dissolve, para não descolar dele.
    func mostrarFrente(_ nova: CGImage?, transicao: TimeInterval) {
        guard (frente.contents as AnyObject?) !== nova else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if transicao > 0 {
            let fade = CATransition()
            fade.type = .fade
            fade.duration = transicao
            frente.add(fade, forKey: Self.chaveDaTransicao)
        }
        frente.contents = nova
        CATransaction.commit()
    }

    // MARK: acessório e efeito (INA-F38)

    /// Transformação da âncora: translação · giro · escala em volta do centro (a camada tem y para cima).
    private func transformacao(_ a: AncoraDaCabeca) -> CATransform3D {
        let l = lado
        var t = CATransform3DMakeTranslation(CGFloat(a.dx) * l, -CGFloat(a.dy) * l, 0)
        t = CATransform3DRotate(t, CGFloat(-a.giro), 0, 0, 1)
        return CATransform3DScale(t, CGFloat(a.escala), CGFloat(a.escala), 1)
    }

    private var opacidadeAlvo: Float { acessorioAtual != nil && ancora != nil ? 1 : 0 }

    /// Veste o acessório na âncora do quadro; sem âncora ele some (fade), com "Reduzir movimento" sem transição.
    func vestir(_ nova: CGImage?, pecas novasPecas: [Acessorio]?, ancora novaAncora: AncoraDaCabeca?) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        ancora = novaAncora
        if let novaAncora {
            if novaAncora.centro != centroDaCabeca {
                centroDaCabeca = novaAncora.centro
                ajustarGeometriaDoAcessorioEDoEfeito()
            }
            acessorio.transform = transformacao(novaAncora)
        }
        let anterior = acessorioAtual
        let trocouImagem = nova !== anterior
        let trocou = novasPecas != pecasAtuais
        if trocouImagem {
            acessorioAtual = nova
            if let nova { acessorio.contents = nova }
            acessorio.removeAnimation(forKey: Self.chaveDaSaida)
        }
        pecasAtuais = novasPecas
        // Troca de vista (mesmas peças, outra arte): só o `contents`, sem puf e sem fade.
        let saindo = trocou && nova == nil && anterior != nil
        if trocou { animarTroca(saindo: saindo) }
        ajustarOpacidade(comFade: !saindo)
        CATransaction.commit()
    }

    private func animarTroca(saindo: Bool) {
        guard !reduzirMovimento else { return }
        let t = acessorio.transform
        let encolhido = CATransform3DScale(t, Self.escalaDoPuf, Self.escalaDoPuf, 1)
        if saindo {
            guard acessorio.opacity > 0 else { return }
            let encolher = CABasicAnimation(keyPath: "transform")
            encolher.fromValue = NSValue(caTransform3D: t)
            encolher.toValue = NSValue(caTransform3D: encolhido)
            let sumir = CABasicAnimation(keyPath: "opacity")
            sumir.fromValue = acessorio.opacity
            sumir.toValue = 0
            let grupo = CAAnimationGroup()
            grupo.animations = [encolher, sumir]
            grupo.duration = Self.saidaDoAcessorio
            acessorio.add(grupo, forKey: Self.chaveDaSaida)
        } else if opacidadeAlvo == 1 {
            let mola = CASpringAnimation(keyPath: "transform")
            mola.fromValue = NSValue(caTransform3D: encolhido)
            mola.toValue = NSValue(caTransform3D: t)
            mola.stiffness = 320
            mola.damping = 14
            mola.duration = min(mola.settlingDuration, Self.limiteDaMola)
            let aparecer = CABasicAnimation(keyPath: "opacity")
            aparecer.fromValue = 0
            aparecer.toValue = 1
            aparecer.duration = Self.fadeDoAcessorio
            let grupo = CAAnimationGroup()
            grupo.animations = [mola, aparecer]
            grupo.duration = mola.duration
            acessorio.add(grupo, forKey: Self.chaveDoPuf)
        }
    }

    private func ajustarOpacidade(comFade: Bool) {
        let alvo = opacidadeAlvo
        guard acessorio.opacity != alvo else { return }
        let de = acessorio.presentation()?.opacity ?? acessorio.opacity
        acessorio.opacity = alvo
        guard comFade, !reduzirMovimento, acessorio.animation(forKey: Self.chaveDoPuf) == nil else { return }
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = de
        fade.toValue = alvo
        fade.duration = Self.fadeDoAcessorio
        acessorio.add(fade, forKey: Self.chaveDoFade)
    }

    /// Dispara o efeito quando o número muda. A primeira chamada só memoriza (efeito antigo não repete).
    func tocar(_ novo: (imagem: CGImage, tipo: Efeito, numero: Int)?) {
        guard let anterior = ultimoEfeito else {
            ultimoEfeito = novo?.numero ?? 0
            return
        }
        guard let novo else {
            // O humor largou o efeito (interrupção): some na hora, sem esperar o fim da animação.
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            efeito.removeAnimation(forKey: Self.chaveDoEfeito)
            efeito.opacity = 0
            CATransaction.commit()
            return
        }
        guard novo.numero != anterior else { return }
        ultimoEfeito = novo.numero
        guard !reduzirMovimento else { return }
        let l = lado
        guard l > 0 else { return }
        pivoDoEfeito = Self.pivos[novo.tipo] ?? CGPoint(x: 0.5, y: 0.5)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        efeito.contents = novo.imagem
        ajustarGeometriaDoAcessorioEDoEfeito()
        efeito.opacity = 0
        efeito.removeAnimation(forKey: Self.chaveDoEfeito)
        CATransaction.commit()

        let total = Self.duracaoDoEfeito
        let pop = CASpringAnimation(keyPath: "transform.scale")
        pop.fromValue = Self.escalaInicialDoEfeito
        pop.toValue = 1
        pop.stiffness = 260
        pop.damping = 12
        pop.duration = min(pop.settlingDuration, Self.limiteDaMola)

        // Pontos (segundos, opacidade); o fim some nos últimos 0,5 s.
        var pontos: [(TimeInterval, Float)] = [(0, 0), (0.1, 1), (total - Self.fimDoEfeito, 1), (total, 0)]
        switch novo.tipo {
        case .lampada:
            pontos = [(0, 0), (0.1, 1), (0.25, 0.4), (0.5, 1), (total - Self.fimDoEfeito, 1), (total, 0)]
        case .estrelinhas, .brilho:
            pontos = [(0, 0), (0.1, 1), (0.3, 0.5), (0.5, 1), (total - Self.fimDoEfeito, 1), (total, 0)]
        default: break
        }
        let opacidade = CAKeyframeAnimation(keyPath: "opacity")
        opacidade.values = pontos.map { $0.1 }
        opacidade.keyTimes = pontos.map { NSNumber(value: $0.0 / total) }
        opacidade.duration = total

        let sobe = ([.coracao, .notas, .chuvaDeCoracoes, .bolhasDeSabao, .baloes].contains(novo.tipo) ? Self.subidaDoCoracao : Self.subidaDoEfeito) * l
        let y = efeito.position.y
        let subida = CAKeyframeAnimation(keyPath: "position.y")
        subida.values = [y, y, y + sobe]
        subida.keyTimes = [0, NSNumber(value: (total - Self.fimDoEfeito) / total), 1]
        subida.duration = total

        let grupo = CAAnimationGroup()
        grupo.animations = [pop, opacidade, subida]
        grupo.duration = total
        efeito.add(grupo, forKey: Self.chaveDoEfeito)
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
