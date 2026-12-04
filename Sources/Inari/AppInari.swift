import AppKit

@MainActor @main
struct AppInari {
    static func main() {
        let app = NSApplication.shared
        let delegado = AppDelegate()
        app.delegate = delegado
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let modelo = ModeloDoApp()
    private var ilha: JanelaDaIlha?
    private var configuracoes: JanelaDeConfiguracoes?

    func applicationDidFinishLaunching(_ notificacao: Notification) {
        modelo.iniciar()
        ilha = JanelaDaIlha(modelo: modelo)
        ilha?.mostrar()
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
