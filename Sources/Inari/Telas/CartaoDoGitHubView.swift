import InariNucleo
import SwiftUI

/// Cartão de um aviso do GitHub (menção, pedido de revisão). Compacto: linha de 38 pt.
struct CartaoDoGitHubView: View {
    let aviso: AvisoDoGitHub
    let modo: ModoDaIlha
    /// Última mudança da lista sob o cursor; dentro da trava de 500 ms o clique é ignorado.
    let mudouEm: Date?
    let aoAbrir: () -> Void
    let aoDispensar: () -> Void

    private var medidas: MedidasDaIlha { .de(modo) }
    private var rotuloDeAcessibilidade: String { "\(aviso.motivo.rotulo): \(aviso.titulo), \(aviso.repositorio)" }

    var body: some View {
        if modo == .compacto { linha } else { cartao }
    }

    private var cartao: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("GitHub · \(aviso.repositorio)")
                    .font(.system(size: 11)).foregroundStyle(Paleta.secundario).lineLimit(1).truncationMode(.middle)
                Text(aviso.motivo.rotulo).font(.system(size: 13, weight: .bold)).foregroundStyle(Paleta.texto)
                Text(aviso.titulo).font(.system(size: 12)).foregroundStyle(Paleta.secundario)
                    .lineLimit(2).truncationMode(.tail)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(rotuloDeAcessibilidade)
            botoes
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 12))
    }

    private var linha: some View {
        HStack(spacing: 8) {
            Text(aviso.motivo.rotulo).font(.system(size: 13, weight: .bold)).foregroundStyle(Paleta.texto).lineLimit(1)
            Text(aviso.titulo)
                .font(.system(size: 12)).foregroundStyle(Paleta.secundario).lineLimit(1).truncationMode(.tail)
                .help("\(aviso.repositorio): \(aviso.titulo)")
            Spacer(minLength: 8)
            botoes
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(rotuloDeAcessibilidade)
        .padding(.horizontal, 10)
        .frame(height: medidas.linhaDeAviso)
        .frame(maxWidth: .infinity)
        .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 10))
    }

    private func agir(_ acao: () -> Void) {
        guard aceitaClique(agora: Date(), ultimaMudanca: mudouEm) else { return }
        acao()
    }

    private var botoes: some View {
        HStack(spacing: 8) {
            Button(tr("Abrir", "Open")) { agir(aoAbrir) }
                .buttonStyle(BotaoCheio(altura: medidas.botao))
            Button(tr("Dispensar", "Dismiss")) { agir(aoDispensar) }
                .buttonStyle(BotaoContorno(altura: medidas.botao))
        }
    }
}
