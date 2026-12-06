import AppKit
import SwiftUI

/// Diz se a janela que hospeda a vista está à vista (`occlusionState` com `.visible`): encoberta, em outro espaço
/// ou minimizada, a raposinha para de trocar quadros (INA-F88). Sem janela conta como encoberta.
struct ObservadorDeOclusao: NSViewRepresentable {
    @Binding var visivel: Bool

    func makeNSView(context: Context) -> VistaQueObserva {
        let vista = VistaQueObserva()
        vista.aoMudar = { novo in if visivel != novo { visivel = novo } }
        return vista
    }

    func updateNSView(_ vista: VistaQueObserva, context: Context) {
        vista.aoMudar = { novo in if visivel != novo { visivel = novo } }
    }

    final class VistaQueObserva: NSView {
        var aoMudar: (Bool) -> Void = { _ in }
        private var observador: NSObjectProtocol?

        override func hitTest(_ ponto: NSPoint) -> NSView? { nil }

        /// Sair da janela (nil) tira o observador: sem `deinit`, como no `VistaDoCorpo`.
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let observador { NotificationCenter.default.removeObserver(observador) }
            observador = nil
            if let window {
                observador = NotificationCenter.default.addObserver(
                    forName: NSWindow.didChangeOcclusionStateNotification, object: window, queue: .main
                ) { [weak self] _ in
                    MainActor.assumeIsolated { self?.avisar() }
                }
            }
            // Fora do ciclo de atualização da SwiftUI: mudar o estado aqui dentro dela é proibido.
            DispatchQueue.main.async { [weak self] in self?.avisar() }
        }

        private func avisar() {
            aoMudar(window?.occlusionState.contains(.visible) ?? false)
        }
    }
}
