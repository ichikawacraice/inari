import InariNucleo
import SwiftUI

/// Cartão de uma reunião do calendário, 10 e 1 min antes. Entrar só aparece com link de Meet, Zoom ou Teams.
struct CartaoDeReuniaoView: View {
    let aviso: AvisoDeReuniao
    let modo: ModoDaIlha
    /// Última mudança da lista sob o cursor; dentro da trava de 500 ms o clique é ignorado.
    let mudouEm: Date?
    let aoEntrar: () -> Void
    let aoDispensar: () -> Void

    private var medidas: MedidasDaIlha { .de(modo) }
    private var titulo: String { aviso.evento.titulo.isEmpty ? tr("(sem título)", "(no title)") : aviso.evento.titulo }
    private var rotuloDeAcessibilidade: String {
        "\(tituloDoAvisoDeReuniao(aviso)): \(titulo), \(linhaDaReuniao(aviso.evento))"
    }

    var body: some View {
        if modo == .compacto { linha } else { cartao }
    }

    private var cartao: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(tituloDoAvisoDeReuniao(aviso)).font(.system(size: 11)).foregroundStyle(Paleta.secundario)
                Text(titulo).font(.system(size: 13, weight: .bold)).foregroundStyle(Paleta.texto)
                    .lineLimit(2).truncationMode(.tail)
                Text(linhaDaReuniao(aviso.evento)).font(.system(size: 12)).foregroundStyle(Paleta.secundario)
                    .help(aviso.evento.participantes.joined(separator: ", "))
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
            Text(titulo).font(.system(size: 13, weight: .bold)).foregroundStyle(Paleta.texto)
                .lineLimit(1).truncationMode(.tail)
            Text(linhaDaReuniao(aviso.evento)).font(.system(size: 12)).foregroundStyle(Paleta.secundario).lineLimit(1)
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
            if aviso.evento.link != nil {
                Button(tr("Entrar", "Join")) { agir(aoEntrar) }
                    .buttonStyle(BotaoCheio(altura: medidas.botao))
            }
            Button(tr("Dispensar", "Dismiss")) { agir(aoDispensar) }
                .buttonStyle(BotaoContorno(altura: medidas.botao))
        }
    }
}
