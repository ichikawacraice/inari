import InariNucleo
import SwiftUI

/// Aba Perguntas da ilha: as perguntas do kit `orquestracao`, agrupadas pela sigla do projeto.
struct PerguntasView: View {
    let modelo: ModeloDePerguntas
    let modo: ModoDaIlha
    /// O campo de texto precisa do teclado: a ilha aberta sozinha ainda não é janela-chave.
    let aoPedirTeclado: () -> Void

    var body: some View {
        if let erro = modelo.erro {
            Text(erro).font(.system(size: 13)).foregroundStyle(Paleta.laranja)
        }
        if modelo.grupos.isEmpty {
            Text(tr("Nenhuma pergunta aberta", "No open questions")).font(.system(size: 13)).foregroundStyle(Paleta.secundario)
        }
        ForEach(modelo.grupos, id: \.sigla) { grupo in
            VStack(alignment: .leading, spacing: 6) {
                Text(grupo.sigla).font(.system(size: 11, weight: .semibold)).foregroundStyle(Paleta.secundario)
                ForEach(grupo.perguntas) { p in
                    CartaoDePerguntaView(
                        pergunta: p, desfecho: modelo.desfechos[p.id], modo: modo,
                        aoAceitar: { modelo.aceitarRecomendacao(p) },
                        aoResponder: { modelo.responder(p, com: $0) },
                        aoDispensar: { modelo.dispensar(p) },
                        aoPedirTeclado: aoPedirTeclado)
                }
            }
        }
    }
}

/// Uma pergunta do kit: caso, o que acontece sem decisão, recomendação e as três saídas.
private struct CartaoDePerguntaView: View {
    let pergunta: PerguntaDoKit
    /// Já decidida: o rótulo fica no lugar dos botões até o cartão sair.
    let desfecho: String?
    let modo: ModoDaIlha
    let aoAceitar: () -> Void
    let aoResponder: (String) -> Void
    let aoDispensar: () -> Void
    let aoPedirTeclado: () -> Void

    @State private var texto = ""
    @FocusState private var campoComFoco: Bool

    private var medidas: MedidasDaIlha { .de(modo == .compacto ? .normal : modo) }
    private var temRecomendacao: Bool { !(pergunta.recomendacao ?? "").isEmpty }
    private var textoLimpo: String { texto.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            cabecalho
            if !pergunta.caso.isEmpty {
                Text(pergunta.caso).font(.system(size: 13)).foregroundStyle(Paleta.texto)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            if let seNao = pergunta.seNaoDecidir, !seNao.isEmpty {
                bloco(tr("Se ninguém decidir", "If nobody decides"), seNao, cor: Paleta.secundario)
            }
            if let rec = pergunta.recomendacao, !rec.isEmpty {
                bloco(tr("Recomendação", "Recommendation"), rec, cor: Paleta.laranja)
            }
            if let item = pergunta.item, !item.isEmpty {
                Text(tr("Item \(pergunta.sigla)-\(item)", "Item \(pergunta.sigla)-\(item)")).font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Paleta.secundario)
            }
            if let desfecho {
                Text(desfecho).font(.system(size: 13, weight: .semibold)).foregroundStyle(Paleta.secundario)
                    .frame(minHeight: medidas.botao, alignment: .leading)
            } else {
                saidas
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 12))
    }

    private var cabecalho: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(pergunta.rotulo).font(.system(size: 13, weight: .bold)).foregroundStyle(Paleta.texto)
                .lineLimit(1)
            Text(pergunta.titulo).font(.system(size: 12)).foregroundStyle(Paleta.secundario)
                .lineLimit(2).truncationMode(.tail)
            Spacer(minLength: 0)
        }
        .help(pergunta.titulo)
    }

    private func bloco(_ rotulo: String, _ conteudo: String, cor: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(rotulo).font(.system(size: 11, weight: .semibold)).foregroundStyle(cor)
            Text(conteudo).font(.system(size: 13)).foregroundStyle(Paleta.texto)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
    }

    private var saidas: some View {
        VStack(alignment: .leading, spacing: 8) {
            if temRecomendacao {
                Button(tr("Aceitar recomendação", "Accept recommendation"), action: aoAceitar)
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
                Button(tr("Responder", "Reply"), action: enviar)
                    .buttonStyle(BotaoContorno(altura: medidas.botao))
                    .disabled(textoLimpo.isEmpty)
            }
            Button(tr("Dispensar", "Dismiss"), action: aoDispensar)
                .buttonStyle(BotaoContorno(altura: medidas.botao))
        }
    }

    private func enviar() {
        guard !textoLimpo.isEmpty else { return }
        aoResponder(textoLimpo)
    }
}
