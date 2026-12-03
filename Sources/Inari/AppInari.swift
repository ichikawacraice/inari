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
    private var item: ItemDaBarra?

    func applicationDidFinishLaunching(_ notificacao: Notification) {
        modelo.iniciar()
        item = ItemDaBarra(modelo: modelo)
    }

    func applicationWillTerminate(_ notificacao: Notification) {
        modelo.parar()
    }
}
