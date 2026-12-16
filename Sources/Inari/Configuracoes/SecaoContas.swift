import InariNucleo
import SwiftUI

extension SecaoDeConfiguracao {
    static let contas = SecaoDeConfiguracao(
        id: "contas", titulo: tr("Contas", "Accounts"), icone: "person.2", ordem: 40
    ) { modelo in AnyView(SecaoContasView(modelo: modelo)) }
}

private struct SecaoContasView: View {
    @Bindable var modelo: ModeloDoApp

    var body: some View {
        Form {
            // O mesmo painel da aba Contas da ilha: dar nome, remover, trocar, adicionar e ler cotas.
            ContasView(modelo: modelo.contas, larguraDoNome: 122)
                .padding(12)
                .background(Paleta.preto, in: RoundedRectangle(cornerRadius: 12))
                .environment(\.colorScheme, .dark)
                .listRowInsets(EdgeInsets())
            Section(tr("Troca sugerida", "Suggested switch")) {
                Toggle(tr("Sugerir troca de conta", "Suggest switching accounts"), isOn: $modelo.ajustes.sugerirTroca)
                Toggle(tr("Retomar sessões quando a cota voltar", "Resume sessions when the quota is back"), isOn: $modelo.ajustes.retomarPorCota)
                Text(tr("Quando a cota renova ou você troca de conta, manda “continue” às sessões do app do Claude que pararam por cota, depois de 30 s. Os chats do Orca o próprio Orca retoma (ajuste “Continuar chats automaticamente quando o limite de uso for redefinido”).", "When the quota resets or you switch accounts, sends “continue” to Claude app sessions that stopped on quota, after 30 s. Orca resumes its own chats (setting “Continue chats automatically when a usage limit resets”)."))
                    .font(.callout).foregroundStyle(.secondary)
                Stepper(
                    tr("Avisar a partir de \(modelo.ajustes.limiteDeTroca)% (5 h ou semana)", "Warn from \(modelo.ajustes.limiteDeTroca)% (5 h or week)"), value: $modelo.ajustes.limiteDeTroca,
                    in: AjustesDoInari.limitesDeTroca, step: 5)
                .disabled(!modelo.ajustes.sugerirTroca)
                Text(tr("Quando a conta em uso passa do limite, o Inari indica a conta com mais folga.", "When the account in use passes the limit, Inari points to the account with the most room."))
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
