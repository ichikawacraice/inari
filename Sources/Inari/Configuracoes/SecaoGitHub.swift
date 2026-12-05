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
        case .ok: tr("Lendo as notificações no ritmo que o GitHub pede (no mínimo 1 minuto).", "Reading notifications at the pace GitHub asks for (1 minute at least).")
        case .lendo: tr("Lendo…", "Reading…")
        case .desligado: tr("Desligado.", "Off.")
        case .semGh: tr("GitHub CLI não encontrado. Instale com `brew install gh` e entre com `gh auth login`.", "GitHub CLI not found. Install it with `brew install gh` and sign in with `gh auth login`.")
        case .deslogado: tr("O gh não está logado. No Terminal: `gh auth login`.", "gh is not signed in. In Terminal: `gh auth login`.")
        case .falhou: tr("Não consegui ler as notificações agora; tento de novo no próximo minuto.", "Could not read notifications now; trying again in the next minute.")
        }
    }

    var body: some View {
        Form {
            Section("GitHub") {
                Toggle(tr("Avisos do GitHub", "GitHub notices"), isOn: $modelo.ajustes.github)
                Text(.init(estado)).foregroundStyle(.secondary)
                Button(tr("Ler agora", "Read now")) { modelo.github.lerAgora() }
                    .disabled(!modelo.ajustes.github)
                Text(tr("Menções, pedidos de revisão e atividade no que você abriu. Dispensar só esconde no Inari.", "Mentions, review requests and activity on what you opened. Dismissing only hides it in Inari."))
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
