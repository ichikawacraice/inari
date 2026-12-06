import AppKit
import InariNucleo
import Observation
import SwiftUI

/// A ilha é uma janela que segue a forma; a forma anima dentro dela (ADR 2026-12-03).
/// O `frame` só muda nos extremos: cresce antes de a forma crescer e encolhe depois de ela encolher.
@MainActor
final class JanelaDaIlha: NSPanel {
    private static let esperaParaFecharSozinha: Duration = .milliseconds(1500)

    private let modelo: ModeloDoApp
    private let estado = EstadoDaIlha()
    private var telaAtual: NSScreen?
    private var podeSerChave = false
    private var monitorDeCliques: Any?
    private var encolher: Task<Void, Never>?
    private var fechoSozinho: Task<Void, Never>?
    private var ultimo: Retrato?
    /// App que estava na frente quando a ilha virou janela-chave; recebe o teclado de volta ao fechar.
    private var appAnterior: NSRunningApplication?

    /// O que a janela observa; a diferença entre dois retratos diz o que fazer.
    private struct Retrato: Equatable {
        var pedidos: Int
        var teclado: Int
        var abaPedida: Aba?
        var tela: PreferenciaDeTela
        var modo: ModoDaIlha
        var larguraDaPilula: CGFloat
        var alturaFechada: CGFloat
        var alturaDoConteudo: CGFloat
        var aberta: Bool
        var abertaSozinha: Bool
        var aba: Aba
        var avisos: Int
        var caixaVazia: Bool
        var abrirSozinha: Bool
        var fecharSozinha: Bool
        var fixada: Bool
    }

    init(modelo: ModeloDoApp) {
        self.modelo = modelo
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 100),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: true)
        level = .statusBar
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false // a sombra é da forma
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]

        let vista = IlhaView(
            modelo: modelo, estado: estado, aoAlternar: { [weak self] in self?.alternar() },
            aoAbrirContas: { [weak self] in self?.abrirEmContas() },
            aoAbrirPerguntas: { [weak self] in self?.abrirEmPerguntas() },
            aoAbrirAlertas: { [weak self] in self?.abrirEmAlertas() },
            aoAbrirMusica: { [weak self] in self?.abrirEmMusica() },
            aoAbrirUso: { [weak self] in self?.abrirEmUso() })
        let hospedeiro = NSHostingView(rootView: ComIdioma { vista })
        hospedeiro.sizingOptions = []
        contentView = hospedeiro

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.atualizarTela(seguirMouse: false) }
        }
    }

    override var canBecomeKey: Bool { podeSerChave }
    override var canBecomeMain: Bool { false }

    /// O AppKit empurraria a janela para baixo da barra de menus; a ilha mora acima dela.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    override func cancelOperation(_ remetente: Any?) {
        if estado.aberta { fechar(.esc) }
    }

    /// Mostra a pílula e começa a observar o modelo.
    func mostrar() {
        atualizarTela(seguirMouse: true)
        orderFrontRegardless()
        observar()
        // Fixada, a ilha já nasce aberta, sem tirar o teclado de ninguém (INA-F70).
        if modelo.ajustes.fixarAberta { abrir(sozinha: true, aba: nil) }
    }

    func alternar() {
        if estado.aberta {
            fechar(.recolher)
        } else {
            // Com o aviso "N perguntas pendentes" na pílula, o toque leva à aba Perguntas.
            abrir(sozinha: false, aba: modelo.perguntas.aviso != nil ? .perguntas : nil)
        }
    }

    /// Toque na cota da pílula fechada: abre com foco já na aba Contas.
    func abrirEmContas() {
        if !estado.aberta { abrir(sozinha: false, aba: .contas) }
    }

    /// Toque no selo de perguntas da pílula fechada: abre na aba Perguntas (INA-F42).
    func abrirEmPerguntas() {
        if !estado.aberta { abrir(sozinha: false, aba: .perguntas) }
    }

    /// Toque no CPU e memória da pílula fechada: abre na aba Uso (INA-F73).
    func abrirEmUso() {
        if !estado.aberta { abrir(sozinha: false, aba: .uso) }
    }

    /// Toque na música da pílula fechada: abre na aba Música (INA-F53).
    func abrirEmMusica() {
        if !estado.aberta { abrir(sozinha: false, aba: .musica) }
    }

    /// Toque no selo do sino da pílula fechada: abre na aba "Precisa de você" (INA-F46).
    func abrirEmAlertas() {
        if !estado.aberta { abrir(sozinha: false, aba: .precisaDeVoce) }
    }

    /// Atalho global: fechada abre com foco; aberta sozinha (sem foco) pega o foco; com foco fecha.
    func atalhoGlobal() {
        if !estado.aberta { return abrir(sozinha: false, aba: nil) }
        if !isKeyWindow { return pegarTeclado() }
        fechar(.atalho)
    }

    // MARK: - Teclado

    private static let teclaReturn: UInt16 = 36
    private static let teclaEnterDoTeclado: UInt16 = 76
    private static let teclaEsc: UInt16 = 53

    /// Enter/Esc no cartão do topo, só com a ilha chave (é só assim que as teclas chegam aqui),
    /// na aba "Precisa de você" e fora de campo de texto (aí as teclas são do campo).
    /// Sem foco, o first responder é a janela (ou o hospedeiro); com um elemento SwiftUI focado pelo
    /// teclado é um `KeyViewProxy` (medido): aí o Enter vai ao controle e o Esc só fecha a ilha.
    override func sendEvent(_ evento: NSEvent) {
        guard evento.type == .keyDown, let tecla = teclaDaIlha(evento) else { return super.sendEvent(evento) }
        let semFoco = firstResponder == nil || firstResponder === self || firstResponder === contentView
        switch gesto(para: tecla, em: modelo.cartaoDoTopo, controleComFoco: !semFoco) {
        case .fecharIlha: fechar(.esc)
        case .repassar: super.sendEvent(evento)
        case .nada: break
        case .trocar:
            if modelo.executar(.trocar) { estado.aba = .contas } // como o botão "Trocar para…"
        case let outro: modelo.executar(outro)
        }
    }

    private func teclaDaIlha(_ evento: NSEvent) -> TeclaDaIlha? {
        let modificadores = evento.modifierFlags.intersection(.deviceIndependentFlagsMask)
            .subtracting([.numericPad, .function, .capsLock])
        guard modificadores.isEmpty, !evento.isARepeat, estado.aberta, estado.aba == .precisaDeVoce,
            !(firstResponder is NSText)
        else { return nil }
        switch evento.keyCode {
        case Self.teclaReturn, Self.teclaEnterDoTeclado: return .enter
        case Self.teclaEsc: return .esc
        default: return nil
        }
    }

    // MARK: - Abrir e fechar

    private func abrir(sozinha: Bool, aba: Aba?) {
        guard !estado.aberta else { return }
        if modelo.ajustes.tela == .mouse { atualizarTela(seguirMouse: true) }
        if let aba { estado.aba = aba }
        estado.abertaSozinha = sozinha
        redimensionar(para: tamanhoDaJanela(aberta: true), atraso: 0) // a janela cresce antes da forma
        podeSerChave = !sozinha
        if !sozinha {
            appAnterior = NSWorkspace.shared.frontmostApplication
            makeKey()
        }
        monitorDeCliques = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) {
            [weak self] _ in
            // O clique foi em outro app: ele já fica com o teclado.
            Task { @MainActor in self?.fechar(.cliqueFora, devolverTeclado: false) }
        }
        estado.aberta = true
        modelo.ilhaAbriu()
    }

    /// Um cartão pediu o teclado (campo de texto): a ilha aberta sozinha passa a aceitar foco.
    private func pegarTeclado() {
        guard estado.aberta, !isKeyWindow else { return }
        podeSerChave = true
        if appAnterior == nil { appAnterior = NSWorkspace.shared.frontmostApplication }
        makeKey()
    }

    /// A janela de configurações chama antes de abrir: fecha a ilha; fixada, só solta o teclado.
    func recolher() {
        guard estado.aberta else { return }
        guard fecha(por: .configuracoes, fixada: modelo.ajustes.fixarAberta) else { return soltarTeclado() }
        fechar(.configuracoes)
    }

    /// A ilha fixada fica aberta, mas outra janela do app precisa do teclado.
    private func soltarTeclado() {
        podeSerChave = false
        appAnterior = nil
        if isKeyWindow { resignKey() }
    }

    private func fechar(_ motivo: MotivoDeFechar, devolverTeclado: Bool = true) {
        guard estado.aberta, fecha(por: motivo, fixada: modelo.ajustes.fixarAberta) else { return }
        if let monitorDeCliques { NSEvent.removeMonitor(monitorDeCliques) }
        monitorDeCliques = nil
        fechoSozinho?.cancel()
        fechoSozinho = nil
        podeSerChave = false
        if devolverTeclado, isKeyWindow, let anterior = appAnterior, anterior != NSRunningApplication.current {
            anterior.activate() // devolve o teclado sem esconder a pílula
        }
        appAnterior = nil
        estado.aberta = false
        estado.abertaSozinha = false
        modelo.contas.cancelarTroca() // a caixa de confirmação não sobrevive à ilha fechada
        let reduzir = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        redimensionar(para: tamanhoDaJanela(aberta: false), atraso: reduzir ? 0.18 : 0.3) // encolhe depois
    }

    // MARK: - Tela e tamanho

    private func descricao(de tela: NSScreen, principal: Bool) -> DescricaoDeTela {
        DescricaoDeTela(
            id: tela.numeroDaTela, nome: tela.localizedName, temNotch: tela.safeAreaInsets.top > 0,
            principal: principal, temMouse: NSMouseInRect(NSEvent.mouseLocation, tela.frame, false))
    }

    /// Escolhe a tela pela preferência. "Mouse": só segue o mouse quando `seguirMouse` (abertura, aviso); parada, fica.
    private func atualizarTela(seguirMouse: Bool) {
        let telas = NSScreen.screens
        let descricoes = telas.enumerated().map { descricao(de: $1, principal: $0 == 0) }
        var id = escolherTela(modelo.ajustes.tela, entre: descricoes)
        if modelo.ajustes.tela == .mouse, !seguirMouse, let atual = telaAtual?.numeroDaTela,
            descricoes.contains(where: { $0.id == atual })
        {
            id = atual
        }
        guard let id, let nova = telas.first(where: { $0.numeroDaTela == id }) else { return }
        telaAtual = nova
        estado.alturaFechada = alturaFechada(notch: nova.safeAreaInsets.top)
        modelo.larguraDoNotch = nova.larguraDoNotch
        encolher?.cancel()
        aplicar(tamanhoDaJanela(aberta: estado.aberta))
    }

    /// Forma alvo mais a margem da sombra.
    private func tamanhoDaJanela(aberta: Bool) -> NSSize {
        let forma: NSSize
        if aberta {
            let m = MedidasDaIlha.de(modelo.ajustes.modo)
            forma = NSSize(
                width: m.largura,
                height: alturaAberta(conteudo: estado.alturaDoConteudo, modo: modelo.ajustes.modo))
        } else {
            forma = NSSize(width: modelo.larguraDaPilula, height: estado.alturaFechada)
        }
        return NSSize(
            width: forma.width + 2 * SombraDaIlha.margemLateral,
            height: forma.height + SombraDaIlha.margemInferior)
    }

    /// Cresce já (para a forma ter onde crescer); encolhe só depois de `atraso`.
    private func redimensionar(para novo: NSSize, atraso: TimeInterval) {
        encolher?.cancel()
        let atual = frame.size
        let maior = NSSize(width: max(atual.width, novo.width), height: max(atual.height, novo.height))
        if maior != atual { aplicar(maior) }
        guard maior != novo else { return }
        encolher = Task { [weak self] in
            try? await Task.sleep(for: .seconds(atraso))
            guard !Task.isCancelled else { return }
            self?.aplicar(novo)
        }
    }

    /// Topo da janela = topo da tela; centro x = centro da tela.
    private func aplicar(_ tamanho: NSSize) {
        guard let tela = telaAtual else { return }
        let quadro = NSRect(
            x: tela.frame.midX - tamanho.width / 2, y: tela.frame.maxY - tamanho.height,
            width: tamanho.width, height: tamanho.height)
        if quadro != frame { setFrame(quadro, display: true) }
    }

    private func mouseNaForma() -> Bool {
        let forma = NSRect(
            x: frame.minX + SombraDaIlha.margemLateral, y: frame.minY + SombraDaIlha.margemInferior,
            width: frame.width - 2 * SombraDaIlha.margemLateral, height: frame.height - SombraDaIlha.margemInferior)
        return forma.contains(NSEvent.mouseLocation)
    }

    // MARK: - Observação

    /// Relê o que importa e se rearma para a próxima mudança.
    private func observar() {
        let retrato = withObservationTracking {
            Retrato(
                pedidos: modelo.pedidosDeAbrir, teclado: modelo.pedidosDeTeclado, abaPedida: modelo.abaPedida, tela: modelo.ajustes.tela,
                modo: modelo.ajustes.modo, larguraDaPilula: modelo.larguraDaPilula,
                alturaFechada: estado.alturaFechada, alturaDoConteudo: estado.alturaDoConteudo,
                aberta: estado.aberta, abertaSozinha: estado.abertaSozinha, aba: estado.aba,
                avisos: modelo.avisosNaTela, caixaVazia: modelo.semCartoes,
                abrirSozinha: modelo.ajustes.abrirSozinha, fecharSozinha: modelo.ajustes.fecharSozinha,
                fixada: modelo.ajustes.fixarAberta)
        } onChange: { [weak self] in
            Task { @MainActor in self?.observar() }
        }
        reagir(a: retrato)
    }

    private func reagir(a novo: Retrato) {
        let antigo = ultimo
        ultimo = novo
        guard let antigo else {
            estado.alturaDaForma = novo.alturaDoConteudo
            return
        }
        if novo.tela != antigo.tela { atualizarTela(seguirMouse: true) }
        if novo.pedidos != antigo.pedidos { aoPedirParaAbrir(novo) }
        if novo.teclado != antigo.teclado { pegarTeclado() }
        // Altura do conteúdo ou largura da pílula mudou: cresce antes, encolhe depois da animação.
        if novo.modo != antigo.modo || novo.larguraDaPilula != antigo.larguraDaPilula
            || novo.alturaFechada != antigo.alturaFechada || novo.alturaDoConteudo != antigo.alturaDoConteudo
        {
            redimensionar(para: tamanhoDaJanela(aberta: estado.aberta), atraso: estado.aberta ? 0.55 : 0.3)
        }
        // Só agora, com a janela já do tamanho novo, a forma anima para a altura nova (INA-F33).
        if estado.alturaDaForma != novo.alturaDoConteudo { estado.alturaDaForma = novo.alturaDoConteudo }
        avaliarFechoSozinho(novo)
    }

    private func aoPedirParaAbrir(_ r: Retrato) {
        if r.tela == .mouse { atualizarTela(seguirMouse: true) }
        guard r.abrirSozinha, !estado.aberta else { return }
        // O aviso de cota só abre sozinho se não houver aviso pendente.
        if r.abaPedida == .contas, r.avisos > 0 { return }
        abrir(sozinha: true, aba: r.abaPedida ?? .precisaDeVoce)
    }

    /// Aberta sozinha e solta, com a lista vazia (na aba dos avisos) por 1,5 s e sem o mouse em cima: fecha.
    private func avaliarFechoSozinho(_ r: Retrato) {
        let deve = r.aberta && r.abertaSozinha && r.fecharSozinha && !r.fixada && r.avisos == 0 && r.caixaVazia
            && r.aba == .precisaDeVoce
        guard deve else {
            fechoSozinho?.cancel()
            fechoSozinho = nil
            return
        }
        guard fechoSozinho == nil else { return }
        fechoSozinho = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.esperaParaFecharSozinha)
                guard !Task.isCancelled, let self else { return }
                if !mouseNaForma() {
                    fechar(.listaVazia)
                    return
                }
            }
        }
    }
}

extension NSScreen {
    /// Largura do notch: a tela menos as áreas livres dos dois lados dele; 0 sem notch.
    fileprivate var larguraDoNotch: CGFloat {
        guard let esquerda = auxiliaryTopLeftArea, let direita = auxiliaryTopRightArea else { return 0 }
        return max(0, frame.width - esquerda.width - direita.width)
    }

    fileprivate var numeroDaTela: UInt32 {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }
}
