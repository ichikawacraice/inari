import InariNucleo
import SwiftUI

extension SecaoDeConfiguracao {
    static let contas = SecaoDeConfiguracao(
        id: "contas", titulo: tr("Contas", "Accounts"), icone: "person.2", ordem: 40
    ) { modelo in AnyView(SecaoContasView(modelo: modelo)) }
}

private struct SecaoContasView: View {
    @Bindable var modelo: ModeloDoApp

    private var contas: ModeloDeContas { modelo.contas }

    var body: some View {
        Form {
            Section {
                if contas.linhas.isEmpty {
                    Text(tr("Nenhuma conta encontrada", "No accounts found")).foregroundStyle(.secondary)
                }
                ForEach(contas.linhas) { linha in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(linha.nome).fontWeight(.bold)
                            if linha.ativa {
                                Text(tr("EM USO", "IN USE")).font(.caption2.weight(.bold)).foregroundStyle(.tint)
                            }
                        }
                        Text(tr("5 h: \(linha.cincoHoras) · semana: \(linha.semana)", "5 h: \(linha.cincoHoras) · week: \(linha.semana)"))
                        Text(linha.leitura)
                            .font(.callout)
                            .foregroundStyle(linha.semLeitura ? Paleta.laranja : Color.secondary)
                    }
                    .padding(.vertical, 2)
                }
            }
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
            Section {
                botao
                Text(tr("Trocar de conta fica na ilha, na aba Contas.", "Switching accounts is in the island, on the Accounts tab.")).font(.callout).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    /// Mesmos estados do botão da aba Contas da ilha.
    @ViewBuilder private var botao: some View {
        if contas.trocando {
            Button(contas.estadoDaChave == .pronta ? tr("Ler agora", "Read now") : tr("Ler cotas", "Read quotas")) {}.disabled(true)
        } else if contas.lendo || contas.estadoDaChave == .lendo {
            Button(contas.estadoDaChave == .pronta ? tr("Lendo…", "Reading…") : tr("Esperando o Keychain…", "Waiting for Keychain…")) {}.disabled(true)
        } else if contas.estadoDaChave == .pronta {
            Button(tr("Ler agora", "Read now")) { contas.lerCotas() }
        } else {
            Button(contas.precisaPermitir ? tr("Permitir leitura", "Allow reading") : tr("Ler cotas", "Read quotas")) { contas.lerCotas() }
        }
    }
}
