import InariNucleo
import SwiftUI

struct CartaoView: View {
    let pendencia: Pendencia
    /// Já decidido: mostra o desfecho no lugar dos botões.
    var desfecho: Desfecho? = nil
    /// Provisório: a Tarefa 7 passa a desenhar a linha compacta.
    var modo: ModoDaIlha = .normal
    /// Balão: quantas pendências mais esperam no painel.
    var outras: Int = 0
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
            .help(m.dica)
            if !m.corpo.isEmpty { corpo(m) }
            ForEach(m.perguntas, id: \.texto) { pergunta in
                perguntaView(pergunta)
            }
            HStack(spacing: 8) {
                if let desfecho {
                    Text(desfecho.rotulo).font(.callout.weight(.semibold)).foregroundStyle(.secondary)
                } else {
                    ForEach(m.acoes, id: \.self) { acao in
                        botao(acao, m)
                    }
                }
            }
            // Mesma altura com e sem botões: o cartão decidido não encolhe sob o cursor.
            .frame(minHeight: 24, alignment: .leading)
            if outras > 0 {
                Text("+\(outras) no painel").font(.caption).foregroundStyle(.secondary)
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
                VStack(alignment: .leading, spacing: 6) {
                    Text(m.corpoCompleto)
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                    Text(m.dica).font(.caption2).foregroundStyle(.secondary).textSelection(.enabled)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 140)
        } else {
            // Sem `lineLimit`: o corte (240 caracteres, 6 linhas) é do núcleo, que então oferece "Ver tudo".
            // Linha longa que embrulha ocupa mais linhas na tela, mas nunca some sem aviso.
            Text(m.corpo)
                .font(.system(.caption, design: .monospaced))
                .fixedSize(horizontal: false, vertical: true)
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
                .disabled(desfecho != nil)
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
