import InariNucleo
import SwiftUI

extension SecaoDeConfiguracao {
    static let contas = SecaoDeConfiguracao(
        id: "contas", titulo: "Contas", icone: "person.2", ordem: 40
    ) { modelo in AnyView(SecaoContasView(contas: modelo.contas)) }
}

private struct SecaoContasView: View {
    let contas: ModeloDeContas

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
            Button("Ler cotas") { contas.lerCotas() }
        }
    }
}
