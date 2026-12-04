import AppKit
import SwiftUI

extension SecaoDeConfiguracao {
    static let geral = SecaoDeConfiguracao(
        id: "geral", titulo: "Geral", icone: "gearshape", ordem: 10
    ) { modelo in AnyView(SecaoGeralView(modelo: modelo)) }
}

private struct SecaoGeralView: View {
    @Bindable var modelo: ModeloDoApp

    var body: some View {
        Form {
            Section {
                AbrirNoLoginToggle()
                Toggle("Som ao chegar aviso", isOn: $modelo.ajustes.som)
            }
            HooksView()
            Section {
                Button("Sair do Inari") { NSApplication.shared.terminate(nil) }
                    .disabled(modelo.contas.trocando)
            }
        }
        .formStyle(.grouped)
    }
}
