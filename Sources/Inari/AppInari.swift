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

    func applicationDidFinishLaunching(_ notificacao: Notification) {
        modelo.iniciar()
        ilha = JanelaDaIlha(modelo: modelo)
        ilha?.mostrar()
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
