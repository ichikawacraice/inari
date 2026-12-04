import InariNucleo
import SwiftUI

extension SecaoDeConfiguracao {
    static let github = SecaoDeConfiguracao(
        id: "github", titulo: "GitHub", icone: "bell.badge", ordem: 45
    ) { modelo in AnyView(SecaoGitHubView(modelo: modelo)) }
}

private struct SecaoGitHubView: View {
    @Bindable var modelo: ModeloDoApp

    private var estado: String {
        switch modelo.github.estado {
        case .ok: "Lendo as notificações no ritmo que o GitHub pede (no mínimo 1 minuto)."
        case .lendo: "Lendo…"
        case .desligado: "Desligado."
        case .semGh: "GitHub CLI não encontrado. Instale com `brew install gh` e entre com `gh auth login`."
        case .deslogado: "O gh não está logado. No Terminal: `gh auth login`."
        case .falhou: "Não consegui ler as notificações agora; tento de novo no próximo minuto."
        }
    }

    var body: some View {
        Form {
            Section("GitHub") {
                Toggle("Avisos do GitHub", isOn: $modelo.ajustes.github)
                Text(.init(estado)).foregroundStyle(.secondary)
                Button("Ler agora") { modelo.github.lerAgora() }
                    .disabled(!modelo.ajustes.github)
                Text("Menções, pedidos de revisão e atividade no que você abriu. Dispensar só esconde no Inari.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
