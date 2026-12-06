import AppKit
import ApplicationServices
import InariNucleo

@MainActor @main
struct AppInari {
    static func main() {
        // Antes de tudo: o Inari normal fecha os outros abertos, e a conferência não pode fechar o do operador.
        if CommandLine.arguments.contains("--conferir-acessibilidade") {
            let confiavel = AXIsProcessTrusted()
            print("AXIsProcessTrusted=\(confiavel)")
            exit(confiavel ? 0 : 1)
        }
        if let indice = CommandLine.arguments.firstIndex(of: "--capturar-guia"),
            CommandLine.arguments.indices.contains(indice + 1)
        {
            _ = NSApplication.shared
            NSApp.setActivationPolicy(.accessory)
            exit(CapturaDoGuia.capturar(em: URL(fileURLWithPath: CommandLine.arguments[indice + 1])) ? 0 : 1)
        }
        AplicadorDeIdioma.aplicarGravado()
        let app = NSApplication.shared
        let delegado = AppDelegate()
        app.delegate = delegado
        app.setActivationPolicy(.accessory)
        instalarMenuDeEdicao(em: app)
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let modelo = ModeloDoApp()
    private var ilha: JanelaDaIlha?
    private var configuracoes: JanelaDeConfiguracoes?
    private var atalho: AtalhoGlobal?
    private var raposinhaSolta: JanelaDaRaposinha?
    private var guia: JanelaDoGuia?

    /// Quanto o Inari novo espera o antigo sair (o antigo adia a saída enquanto troca de conta).
    private static let esperaPeloAntigo: Duration = .seconds(10)

    func applicationDidFinishLaunching(_ notificacao: Notification) {
        Task { @MainActor in
            guard await fecharOutrosInaris() else {
                NSLog("Inari: outro Inari aberto não saiu (troca de conta em curso?); este fecha.")
                NSApp.terminate(nil)
                return
            }
            // Hooks do Codex já instalados: a cópia fixa passa a ser a deste build, sem pedir nova confiança.
            if let origem = InstaladorDeHooks.caminhoDoHook(noApp: Bundle.main.bundleURL) {
                HookFixo.atualizar(origem: URL(fileURLWithPath: origem), soSeExistir: true)
            }
            iniciar()
        }
    }

    /// Um Inari por vez: pede aos outros do mesmo app que saiam e espera, com prazo. `false` se algum ficou.
    private func fecharOutrosInaris() async -> Bool {
        guard let id = Bundle.main.bundleIdentifier else { return true } // `swift run`, sem pacote .app
        let atual = ProcessInfo.processInfo.processIdentifier
        let abertos = NSRunningApplication.runningApplications(withBundleIdentifier: id)
        let outros = outrasInstancias(abertos.map(\.processIdentifier), atual: atual)
        let aFechar = abertos.filter { outros.contains($0.processIdentifier) }
        guard !aFechar.isEmpty else { return true }
        aFechar.forEach { $0.terminate() }
        let prazo = ContinuousClock.now + Self.esperaPeloAntigo
        while ContinuousClock.now < prazo {
            if aFechar.allSatisfy(\.isTerminated) { return true }
            try? await Task.sleep(for: .milliseconds(200))
        }
        return aFechar.allSatisfy(\.isTerminated)
    }

    private func iniciar() {
        modelo.iniciar()
        ilha = JanelaDaIlha(modelo: modelo)
        ilha?.mostrar()
        let atalho = AtalhoGlobal { [weak self] in self?.ilha?.atalhoGlobal() }
        atalho.registrar(modelo.ajustes.atalho)
        modelo.aoMudarAtalho = { [weak atalho] in atalho?.registrar($0) }
        self.atalho = atalho
        soltarRaposinha(modelo.ajustes.raposinhaSolta)
        modelo.aoMudarRaposinhaSolta = { [weak self] in self?.soltarRaposinha($0) }
        let janela = JanelaDeConfiguracoes(modelo: modelo)
        configuracoes = janela
        // A ilha recolhe antes: ela não é janela-chave da janela de configurações.
        modelo.abrirConfiguracoes = { [weak self] in
            self?.ilha?.recolher()
            self?.configuracoes?.abrir() // sem capturar a janela: ela guarda o modelo, que guarda esta closure
        }
        abrirGuiaSePrimeiraVez()
    }

    /// App limpo (guia nunca visto e nenhum hook do Inari no `settings.json`) abre o guia (INA-F95).
    /// Visto fica gravado já na abertura, e quem já tem hooks é marcado sem ver: fechar no meio não faz voltar.
    private func abrirGuiaSePrimeiraVez() {
        let guia = JanelaDoGuia(modelo: modelo)
        self.guia = guia
        modelo.abrirGuia = { [weak self] in
            self?.ilha?.recolher()
            self?.guia?.abrir()
        }
        guard !modelo.ajustes.guiaVisto else { return }
        let temHooks = InstaladorDeHooks.temHooksDoInari(try? Data(contentsOf: Caminhos.ajustesDoClaude))
        let abre = deveAbrirGuia(guiaVisto: false, temHooks: temHooks)
        modelo.ajustes.guiaVisto = true
        if abre { guia.abrir() }
    }

    /// Uma janela nova a cada vez que solta; ao desligar, ela fecha e a raposinha volta para a ilha (INA-F80).
    private func soltarRaposinha(_ solta: Bool) {
        raposinhaSolta?.fechar()
        raposinhaSolta = nil
        guard solta else { return }
        let janela = JanelaDaRaposinha(modelo: modelo)
        janela.mostrar()
        raposinhaSolta = janela
    }

    /// Sair no meio de uma troca ou de um "Adicionar conta" a interromperia (o Claude ficaria fechado, sem login ou
    /// com o login pela metade): espera acabar. No adicionar, a espera pela outra conta é cancelada e o Claude volta
    /// para a conta de antes (A2-1). Cada comando do fechamento tem prazo, então a espera termina.
    func applicationShouldTerminate(_ app: NSApplication) -> NSApplication.TerminateReply {
        guard modelo.contas.prepararSaida() else { return .terminateNow }
        Task { @MainActor [modelo] in
            while modelo.contas.seguraASaida { try? await Task.sleep(for: .milliseconds(500)) }
            NSApp.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func applicationWillTerminate(_ notificacao: Notification) {
        modelo.parar()
    }
}
