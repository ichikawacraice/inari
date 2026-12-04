import InariNucleo
import SwiftUI

struct PainelView: View {
    @Bindable var modelo: ModeloDoApp

    var body: some View {
        HStack(spacing: 0) {
            RaposinhaView(humor: $modelo.humor)
                .frame(width: 140)
                .padding(8)
            VStack(alignment: .leading, spacing: 12) {
                abas
                if let erro = modelo.erroDeCanal {
                    Text(erro).font(.callout).foregroundStyle(.orange)
                }
                conteudo
                Spacer(minLength: 0)
                rodape
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: 520, height: 360)
        .background(Color.black)
        .preferredColorScheme(.dark)
    }

    private var abas: some View {
        HStack(spacing: 16) {
            aba("Precisa de você (\(modelo.pendencias.count))", .precisaDeVoce)
            aba("Contas", .contas)
        }
    }

    private var rodape: some View {
        HStack {
            Spacer()
            Button {
                modelo.aba = modelo.aba == .ajustes ? .precisaDeVoce : .ajustes
            } label: {
                Image(systemName: "gearshape")
                    .foregroundStyle(modelo.aba == .ajustes ? .primary : .secondary)
            }
            .buttonStyle(.plain)
            .help("Ajustes")
            .accessibilityLabel("Ajustes")
        }
    }

    private func aba(_ titulo: String, _ valor: Aba) -> some View {
        Button { modelo.aba = valor } label: {
            Text(titulo)
                .fontWeight(modelo.aba == valor ? .semibold : .regular)
                .foregroundStyle(modelo.aba == valor ? .primary : .secondary)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private var conteudo: some View {
        switch modelo.aba {
        case .precisaDeVoce:
            if modelo.caixa.itens.isEmpty {
                Text("Tudo seguindo").foregroundStyle(.secondary)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(modelo.caixa.itens) { item in
                            CartaoView(pendencia: item.pendencia, desfecho: item.desfecho) { acao, escolhas in
                                modelo.agir(
                                    acao, em: item.pendencia, escolhas: escolhas,
                                    mudouEm: modelo.caixa.ultimaMudanca)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        case .contas:
            ContasView(modelo: modelo.contas)
        case .ajustes:
            AjustesView(contas: modelo.contas)
        }
    }
}
