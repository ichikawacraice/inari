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
        case .ok: tr("Verificando as notificações do GitHub com pelo menos 1 minuto entre verificações.", "Checking GitHub notifications at least 1 minute apart.")
        case .lendo: tr("Lendo…", "Reading…")
        case .desligado: tr("Desligado.", "Off.")
        case .semGh: tr("GitHub CLI não encontrado. Instale com `brew install gh` e entre com `gh auth login`.", "GitHub CLI not found. Install it with `brew install gh` and sign in with `gh auth login`.")
        case .deslogado: tr("Entre no GitHub pelo Terminal com `gh auth login`.", "Sign in to GitHub in Terminal with `gh auth login`.")
        case .falhou: tr("Não consegui ler as notificações agora; tento de novo no próximo minuto.", "Could not read notifications now; trying again in the next minute.")
        }
    }

    var body: some View {
        Form {
            Section("GitHub") {
                Toggle(tr("Avisos do GitHub", "GitHub alerts"), isOn: $modelo.ajustes.github)
                Text(.init(estado)).foregroundStyle(.secondary)
                Button(tr("Ler agora", "Read now")) { modelo.github.lerAgora() }
                    .disabled(!modelo.ajustes.github)
                Text(tr("Menções, pedidos de revisão e atualizações nos itens que você abriu. Dispensar só esconde no Inari.", "Mentions, review requests, and updates on items you opened. Dismissing only hides it in Inari."))
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
