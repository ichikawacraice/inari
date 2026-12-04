import InariNucleo
import SwiftUI

struct ContasView: View {
    let modelo: ModeloDeContas

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let aviso = modelo.aviso {
                Text(aviso).font(.callout).foregroundStyle(.orange)
            }
            if let mensagem = modelo.mensagem {
                Text(mensagem).font(.callout).foregroundStyle(.orange)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if modelo.linhas.isEmpty {
                        Text("Nenhuma conta encontrada").foregroundStyle(.secondary)
                    }
                    ForEach(modelo.linhas) { linha in
                        LinhaDeContaView(linha: linha)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            botao
        }
    }

    @ViewBuilder private var botao: some View {
        if modelo.lendo || modelo.estadoDaChave == .lendo {
            Button(modelo.estadoDaChave == .pronta ? "Lendo…" : "Esperando o Keychain…") {}.disabled(true)
        } else if modelo.estadoDaChave == .pronta {
            Button("Ler agora") { modelo.lerCotas() }
        } else {
            Button("Ler cotas") { modelo.lerCotas() }
        }
    }
}

private struct LinhaDeContaView: View {
    let linha: LinhaDeConta

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(linha.ativa ? "● \(linha.nome)" : linha.nome)
                .font(.callout.weight(linha.ativa ? .bold : .regular))
            HStack(spacing: 12) {
                Text(linha.cincoHoras)
                Text(linha.semana)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            Text(linha.leitura)
                .font(.caption)
                .foregroundStyle(linha.semLeitura ? Color.orange : Color.secondary)
        }
    }
}
