import InariNucleo
import SwiftUI

struct CartaoView: View {
    let pendencia: Pendencia
    let aoAgir: (Acao, [String: [String]]) -> Void

    @State private var expandido = false
    @State private var escolhas: [String: [String]] = [:]

    private var modelo: ModeloDeCartao { cartao(de: pendencia) }

    var body: some View {
        let m = modelo
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(m.cabecalho).font(.caption).foregroundStyle(.secondary)
                Text("·").font(.caption).foregroundStyle(.secondary)
                Text(m.titulo).font(.callout.weight(.semibold))
            }
            if !m.corpo.isEmpty { corpo(m) }
            ForEach(m.perguntas, id: \.texto) { pergunta in
                perguntaView(pergunta)
            }
            HStack(spacing: 8) {
                ForEach(m.acoes, id: \.self) { acao in
                    botao(acao, m)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder private func corpo(_ m: ModeloDeCartao) -> some View {
        let truncado = m.corpo != m.corpoCompleto
        if expandido && truncado {
            ScrollView {
                Text(m.corpoCompleto)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 140)
        } else {
            Text(m.corpo)
                .font(.system(.caption, design: .monospaced))
                .lineLimit(6)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        if truncado {
            Button(expandido ? "Ver menos" : "Ver tudo") { expandido.toggle() }
                .buttonStyle(.link)
                .font(.caption)
        }
    }

    private func perguntaView(_ pergunta: Pergunta) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(pergunta.texto).font(.callout)
            ForEach(pergunta.opcoes, id: \.self) { opcao in
                let marcada = escolhas[pergunta.texto, default: []].contains(opcao)
                Button {
                    alternar(opcao, em: pergunta)
                } label: {
                    Label(opcao, systemImage: icone(marcada: marcada, multipla: pergunta.multipla))
                        .font(.caption)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func icone(marcada: Bool, multipla: Bool) -> String {
        if multipla { return marcada ? "checkmark.square.fill" : "square" }
        return marcada ? "largecircle.fill.circle" : "circle"
    }

    private func alternar(_ opcao: String, em pergunta: Pergunta) {
        var atuais = escolhas[pergunta.texto, default: []]
        if pergunta.multipla {
            if let i = atuais.firstIndex(of: opcao) { atuais.remove(at: i) } else { atuais.append(opcao) }
        } else {
            atuais = [opcao]
        }
        escolhas[pergunta.texto] = atuais
    }

    private func botao(_ acao: Acao, _ m: ModeloDeCartao) -> some View {
        Button(rotulo(acao)) { aoAgir(acao, escolhas) }
            .disabled(acao == .responder && !respondivel(m))
    }

    private func respondivel(_ m: ModeloDeCartao) -> Bool {
        !m.perguntas.isEmpty && m.perguntas.allSatisfy { !escolhas[$0.texto, default: []].isEmpty }
    }

    private func rotulo(_ acao: Acao) -> String {
        switch acao {
        case .permitir: "Permitir"
        case .negar: "Negar"
        case .responder: "Responder"
        case .abrirNoClaude: "Abrir no Claude"
        case .dispensar: "Dispensar"
        }
    }
}
