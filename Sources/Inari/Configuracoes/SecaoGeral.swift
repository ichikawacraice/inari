import AppKit
import InariNucleo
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
                Picker("Atalho para abrir a ilha", selection: $modelo.ajustes.atalho) {
                    ForEach(AtalhoDaIlha.allCases, id: \.self) { Text($0.rotulo).tag($0) }
                }
            } footer: {
                Text("Com a ilha aberta pelo atalho ou por clique, Enter faz a ação principal do primeiro cartão e Esc a recusa.")
            }
            Section {
                LabeledContent("Botões do app do Claude") {
                    if modelo.apertaNoClaude {
                        Text("Permitido").foregroundStyle(.secondary)
                    } else {
                        Button("Permitir na Acessibilidade") { ApertadorDoClaude.pedirPermissao() }
                    }
                }
            } footer: {
                Text("Deixa o cartão de sessão sugerida criar a sessão, fazer aqui ou descartar sem abrir o app.")
            }
            .onAppear { modelo.relerPermissaoDeAcessibilidade() }
            HooksView(produto: .claude)
            HooksView(produto: .codex)
            Section {
                Button("Sair do Inari") { NSApplication.shared.terminate(nil) }
                    .disabled(modelo.contas.trocando)
            }
        }
        .formStyle(.grouped)
    }
}
