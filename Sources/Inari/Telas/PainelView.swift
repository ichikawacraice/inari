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
            if modelo.pendencias.isEmpty {
                Text("Tudo seguindo").foregroundStyle(.secondary)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(modelo.pendencias) { p in
                            Text("\(p.projeto) · \(rotulo(p.tipo))")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        case .contas:
            Text("Em breve").foregroundStyle(.secondary)
        }
    }

    private func rotulo(_ tipo: Pendencia.Tipo) -> String {
        switch tipo {
        case .permissao: "pede permissão"
        case .pergunta: "tem uma pergunta"
        case .sessaoParada: "sessão parada"
        case .turnoFalhou: "o turno falhou"
        }
    }
}
