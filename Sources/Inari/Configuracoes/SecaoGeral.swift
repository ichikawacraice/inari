import AppKit
import InariNucleo
import SwiftUI

extension SecaoDeConfiguracao {
    static let geral = SecaoDeConfiguracao(
        id: "geral", titulo: tr("Geral", "General"), icone: "gearshape", ordem: 10
    ) { modelo in AnyView(SecaoGeralView(modelo: modelo)) }
}

private struct SecaoGeralView: View {
    @Bindable var modelo: ModeloDoApp

    var body: some View {
        Form {
            Section {
                Picker(tr("Idioma", "Language"), selection: $modelo.ajustes.idioma) {
                    ForEach(PreferenciaDeIdioma.allCases, id: \.self) { Text($0.rotulo).tag($0) }
                }
            } footer: {
                Text(tr(
                    "Automático segue o idioma do macOS. A troca vale na hora.",
                    "Automatic follows the macOS language. The change applies right away."))
            }
            .onChange(of: modelo.ajustes.idioma) { _, nova in AplicadorDeIdioma.aplicar(nova) }
            Section {
                AbrirNoLoginToggle()
                Toggle(tr("Som ao chegar aviso", "Sound on new alert"), isOn: $modelo.ajustes.som)
                Toggle(
                    tr("Avisar quando uma dona entrega, para ou pergunta", "Notify when an owner session delivers, stops or asks"),
                    isOn: $modelo.ajustes.avisarDonas)
                Toggle(
                    tr("Perguntas das sessões do Orca", "Questions from Orca sessions"),
                    isOn: $modelo.ajustes.orca)
                Toggle(
                    tr("Sessões do app do Claude e itens do kit na aba Sessões", "Claude app sessions and kit items in the Sessions tab"),
                    isOn: $modelo.ajustes.sessoesDoAppClaude)
                Picker(tr("Atalho para abrir a ilha", "Shortcut to open the island"), selection: $modelo.ajustes.atalho) {
                    ForEach(AtalhoDaIlha.allCases, id: \.self) { Text($0.rotulo).tag($0) }
                }
            } footer: {
                Text(tr(
                    "Com a ilha aberta pelo atalho ou por clique, Enter faz a ação principal do primeiro cartão e Esc a recusa.",
                    "With the island opened by the shortcut or a click, Enter runs the first card's main action and Esc declines it."))
            }
            Section {
                LabeledContent(tr("Botões do app do Claude", "Claude app buttons")) {
                    if modelo.apertaNoClaude {
                        Text(tr("Permitido", "Allowed")).foregroundStyle(.secondary)
                    } else {
                        Button(tr("Permitir na Acessibilidade", "Allow in Accessibility")) { ApertadorDoClaude.pedirPermissao() }
                    }
                }
            } footer: {
                Text(tr(
                    "Deixa o cartão de sessão sugerida criar a sessão, fazer aqui ou descartar sem abrir o app.",
                    "Lets the suggested-session card create the session, do it here or dismiss it without opening the app."))
            }
            .onAppear { modelo.relerPermissaoDeAcessibilidade() }
            HooksView(produto: .claude)
            HooksView(produto: .codex)
            Section {
                Button(tr("Abrir o guia de primeira abertura", "Open the first-run guide")) { modelo.abrirGuia() }
            } footer: {
                Text(tr(
                    "Passo a passo: hooks, permissões do macOS e o básico da ilha.",
                    "Step by step: hooks, macOS permissions and the island basics."))
            }
            Section {
                Button(tr("Sair do Inari", "Quit Inari")) { NSApplication.shared.terminate(nil) }
                    .disabled(modelo.contas.trocando)
            }
        }
        .formStyle(.grouped)
    }
}
