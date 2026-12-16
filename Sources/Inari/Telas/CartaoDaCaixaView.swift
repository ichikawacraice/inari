import InariNucleo
import SwiftUI

/// Cartão vindo da caixa por arquivo (`caixa/entrada/<id>.json`): caso, o que acontece sem decisão, recomendação
/// e a resposta. Sempre cartão normal, também no modo compacto (não cabe numa linha).
struct CartaoDaCaixaView: View {
    let cartao: CartaoDaCaixa
    /// Já respondido: o rótulo fica no lugar dos botões até o cartão sair.
    var desfecho: String? = nil
    let modo: ModoDaIlha
    let aoAceitarRecomendacao: () -> Void
    let aoResponder: (String) -> Void
    /// O campo de texto precisa do teclado: a ilha aberta sozinha ainda não é janela-chave.
    let aoPedirTeclado: () -> Void
    /// Só nos cartões que se pode esconder sem responder (sessões do Orca).
    var aoDispensar: (() -> Void)? = nil

    @State private var texto = ""
    @FocusState private var campoComFoco: Bool

    private var medidas: MedidasDaIlha { .de(modo == .compacto ? .normal : modo) }
    private var recomendada: String? { respostaDaRecomendacao(cartao) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            cabecalho
            if !cartao.corpo.isEmpty {
                Text(cartao.corpo).font(.system(size: 13)).foregroundStyle(Paleta.texto)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            if let seNao = cartao.seNaoDecidir, !seNao.isEmpty {
                bloco(tr("Se não houver decisão", "If no decision is made"), seNao, cor: Paleta.secundario)
            }
            if let rec = cartao.recomendacao, !rec.isEmpty {
                bloco(tr("Recomendação", "Recommendation"), rec, cor: Paleta.laranja)
            }
            if let desfecho {
                Text(desfecho).font(.system(size: 13, weight: .semibold)).foregroundStyle(Paleta.secundario)
                    .frame(minHeight: medidas.botao, alignment: .leading)
            } else {
                resposta
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 12))
    }

    private var cabecalho: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(origemCurta).font(.system(size: 13, weight: .bold)).foregroundStyle(Paleta.texto)
                .lineLimit(1)
            Text(cartao.titulo).font(.system(size: 12)).foregroundStyle(Paleta.secundario)
                .lineLimit(2).truncationMode(.tail)
            Spacer(minLength: 0)
            if let aoDispensar, desfecho == nil {
                Button(action: aoDispensar) { Image(systemName: "xmark") }
                    .buttonStyle(.plain).foregroundStyle(Paleta.secundario)
                    .help(tr("Dispensar", "Dismiss"))
                    .accessibilityLabel(tr("Dispensar", "Dismiss"))
            }
        }
        .help(cartao.titulo)
    }

    /// `projeto · id`; sem projeto, só o id.
    private var origemCurta: String {
        // O id do Orca é técnico (sessão e turno): o nome do app diz mais.
        let id = cartao.origem == origemDoOrca ? "Orca" : cartao.id
        guard let projeto = cartao.projeto, !projeto.isEmpty else { return id }
        return "\(projeto) · \(id)"
    }

    private func bloco(_ rotulo: String, _ conteudo: String, cor: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(rotulo).font(.system(size: 11, weight: .semibold)).foregroundStyle(cor)
            Text(conteudo).font(.system(size: 13)).foregroundStyle(Paleta.texto)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
    }

    @ViewBuilder private var resposta: some View {
        switch cartao.resposta {
        case .aviso:
            Button(cartao.origem == origemDoOrca ? tr("Abrir no Orca", "Open in Orca") : tr("Ciente", "Got it"),
                   action: aoAceitarRecomendacao)
                .buttonStyle(BotaoCheio(altura: medidas.botao))
        case .opcoes(let opcoes, let padrao):
            VStack(alignment: .leading, spacing: 6) {
                ForEach(opcoes, id: \.self) { opcao in
                    if opcao == padrao {
                        Button(opcao) { aoResponder(opcao) }
                            .buttonStyle(BotaoCheio(altura: medidas.botao))
                    } else {
                        Button(opcao) { aoResponder(opcao) }
                            .buttonStyle(BotaoContorno(altura: medidas.botao))
                    }
                }
            }
        case .texto:
            VStack(alignment: .leading, spacing: 8) {
                if recomendada != nil {
                    Button(tr("Seguir a recomendação", "Follow the recommendation"), action: aoAceitarRecomendacao)
                        .buttonStyle(BotaoCheio(altura: medidas.botao))
                }
                HStack(spacing: 8) {
                    TextField(tr("Ou escreva a sua resposta", "Or write your own answer"), text: $texto, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .foregroundStyle(Paleta.texto)
                        .lineLimit(1...4)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Paleta.preto, in: RoundedRectangle(cornerRadius: 7))
                        .focused($campoComFoco)
                        .onTapGesture {
                            aoPedirTeclado()
                            campoComFoco = true
                        }
                        .onSubmit(enviar)
                    Button(tr("Enviar", "Send"), action: enviar)
                        .buttonStyle(BotaoContorno(altura: medidas.botao))
                        .disabled(textoLimpo.isEmpty)
                }
            }
        }
    }

    private var textoLimpo: String { texto.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func enviar() {
        guard !textoLimpo.isEmpty else { return }
        aoResponder(textoLimpo)
    }
}
