import InariNucleo
import SwiftUI

extension SecaoDeConfiguracao {
    static let contas = SecaoDeConfiguracao(
        id: "contas", titulo: "Contas", icone: "person.2", ordem: 40
    ) { modelo in AnyView(SecaoContasView(modelo: modelo)) }
}

private struct SecaoContasView: View {
    @Bindable var modelo: ModeloDoApp

    private var contas: ModeloDeContas { modelo.contas }

    var body: some View {
        Form {
            Section {
                if contas.linhas.isEmpty {
                    Text("Nenhuma conta encontrada").foregroundStyle(.secondary)
                }
                ForEach(contas.linhas) { linha in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(linha.nome).fontWeight(.bold)
                            if linha.ativa {
                                Text("EM USO").font(.caption2.weight(.bold)).foregroundStyle(.tint)
                            }
                        }
                        Text("5 h: \(linha.cincoHoras) · semana: \(linha.semana)")
                        Text(linha.leitura)
                            .font(.callout)
                            .foregroundStyle(linha.semLeitura ? Paleta.laranja : Color.secondary)
                    }
                    .padding(.vertical, 2)
                }
            }
            Section("Troca sugerida") {
                Toggle("Sugerir troca de conta", isOn: $modelo.ajustes.sugerirTroca)
                Toggle("Retomar sessões quando a cota voltar", isOn: $modelo.ajustes.retomarPorCota)
                Text("Quando a cota renova ou você troca de conta, manda “continue” às sessões do app do Claude que pararam por cota, depois de 30 s.")
                    .font(.callout).foregroundStyle(.secondary)
                Stepper(
                    "Avisar a partir de \(modelo.ajustes.limiteDeTroca)% (5 h ou semana)", value: $modelo.ajustes.limiteDeTroca,
                    in: AjustesDoInari.limitesDeTroca, step: 5)
                .disabled(!modelo.ajustes.sugerirTroca)
                Text("Quando a conta em uso passa do limite, o Inari indica a conta com mais folga.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section {
                botao
                Text("Trocar de conta fica na ilha, na aba Contas.").font(.callout).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    /// Mesmos estados do botão da aba Contas da ilha.
    @ViewBuilder private var botao: some View {
        if contas.trocando {
            Button(contas.estadoDaChave == .pronta ? "Ler agora" : "Ler cotas") {}.disabled(true)
        } else if contas.lendo || contas.estadoDaChave == .lendo {
            Button(contas.estadoDaChave == .pronta ? "Lendo…" : "Esperando o Keychain…") {}.disabled(true)
        } else if contas.estadoDaChave == .pronta {
            Button("Ler agora") { contas.lerCotas() }
        } else {
            Button(contas.precisaPermitir ? "Permitir leitura" : "Ler cotas") { contas.lerCotas() }
        }
    }
}
