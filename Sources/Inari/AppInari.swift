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
        let janela = JanelaDeConfiguracoes(modelo: modelo)
        configuracoes = janela
        // A ilha recolhe antes: ela não é janela-chave da janela de configurações.
        modelo.abrirConfiguracoes = { [weak self] in
            self?.ilha?.recolher()
            janela.abrir()
        }
    }

    /// Sair no meio de uma troca a interromperia (o Claude ficaria fechado ou com o login pela metade): espera ela acabar.
    func applicationShouldTerminate(_ app: NSApplication) -> NSApplication.TerminateReply {
        guard modelo.contas.trocando else { return .terminateNow }
        Task { @MainActor [modelo] in
            while modelo.contas.trocando { try? await Task.sleep(for: .milliseconds(500)) }
            NSApp.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func applicationWillTerminate(_ notificacao: Notification) {
        modelo.parar()
    }
}
