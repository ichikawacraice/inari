import InariNucleo
import SwiftUI

struct ContasView: View {
    let modelo: ModeloDeContas
    var modo: ModoDaIlha = .normal

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let aviso = modelo.aviso {
                Text(aviso).font(.callout).foregroundStyle(.orange)
            }
            if modelo.trocando {
                Text("Trocando… o Claude fecha e abre de novo (pode levar 1 a 2 min). Não abra o Claude até terminar.")
                    .font(.callout).foregroundStyle(.secondary)
            } else if let mensagem = modelo.mensagem {
                Text(mensagem).font(.callout).foregroundStyle(.orange)
            }
            // Sem `ScrollView` própria: a ilha rola e mede o conteúdo inteiro.
            VStack(alignment: .leading, spacing: 10) {
                if modelo.linhas.isEmpty {
                    Text("Nenhuma conta encontrada").foregroundStyle(.secondary)
                }
                ForEach(modelo.linhas) { linha in
                    LinhaDeContaView(linha: linha, modelo: modelo)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            botao
        }
        .onDisappear { modelo.cancelarTroca() }
    }

    @ViewBuilder private var botao: some View {
        if modelo.trocando {
            Button(modelo.estadoDaChave == .pronta ? "Ler agora" : "Ler cotas") {}.disabled(true)
        } else if modelo.lendo || modelo.estadoDaChave == .lendo {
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
    let modelo: ModeloDeContas

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(linha.ativa ? "● \(linha.nome)" : linha.nome)
                    .font(.callout.weight(linha.ativa ? .bold : .regular))
                Spacer()
                if linha.podeTrocar {
                    Button("Trocar") { modelo.pedirTroca(linha.id) }
                        .controlSize(.small)
                        .disabled(modelo.trocando || modelo.lendo || modelo.pedido != nil)
                }
            }
            HStack(spacing: 12) {
                Text(linha.cincoHoras)
                Text(linha.semana)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            Text(linha.leitura)
                .font(.caption)
                .foregroundStyle(linha.semLeitura ? Color.orange : Color.secondary)
            if let pedido = modelo.pedido, pedido.id == linha.id { caixa(pedido) }
        }
    }

    private func caixa(_ pedido: ModeloDeContas.PedidoDeTroca) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(pedido.confirmacao?.texto ?? "Conferindo as conversas…").font(.caption)
            HStack {
                Button("Cancelar") { modelo.cancelarTroca() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Fechar o Claude e trocar") { modelo.confirmarTroca(agora: Date()) }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .disabled(pedido.confirmacao == nil || modelo.lendo)
            }
        }
        .padding(8)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
    }
}
