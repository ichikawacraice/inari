import InariNucleo
import SwiftUI

/// Cartão laranja do lembrete (água, alongar). Compacto: linha de 38 pt.
struct CartaoDeLembreteView: View {
    let tipo: TipoDeLembrete
    let minutos: Int
    let modo: ModoDaIlha
    /// Última mudança da lista sob o cursor; dentro da trava de 500 ms o clique é ignorado.
    let mudouEm: Date?
    let aoConfirmar: () -> Void
    let aoAdiar: () -> Void

    private var medidas: MedidasDaIlha { .de(modo) }

    var body: some View {
        if modo == .compacto { linha } else { cartao }
    }

    private var cartao: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(tipo.titulo).font(.system(size: 13, weight: .bold))
                Text(tipo.resumo(minutos: minutos)).font(.system(size: 12)).opacity(0.8)
            }
            Spacer(minLength: 8)
            botoes
        }
        .foregroundStyle(Paleta.sobreLaranja)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Paleta.laranja, in: RoundedRectangle(cornerRadius: 12))
    }

    private var linha: some View {
        HStack(spacing: 8) {
            Text(tipo.titulo).font(.system(size: 13, weight: .bold)).lineLimit(1)
            Text(tipo.resumo(minutos: minutos))
                .font(.system(size: 12)).opacity(0.8).lineLimit(1).truncationMode(.tail)
            Spacer(minLength: 8)
            botoes
        }
        .foregroundStyle(Paleta.sobreLaranja)
        .padding(.horizontal, 10)
        .frame(height: medidas.linhaDeAviso)
        .frame(maxWidth: .infinity)
        .background(Paleta.laranja, in: RoundedRectangle(cornerRadius: 10))
    }

    private func agir(_ acao: () -> Void) {
        guard aceitaClique(agora: Date(), ultimaMudanca: mudouEm) else { return }
        acao()
    }

    private var botoes: some View {
        HStack(spacing: 8) {
            Button(tipo.confirmar) { agir(aoConfirmar) }
                .buttonStyle(BotaoCheio(altura: medidas.botao, fundo: Paleta.preto, cor: Paleta.texto))
            Button(tr("Adiar 10 min", "Snooze 10 min")) { agir(aoAdiar) }
                .buttonStyle(BotaoContorno(altura: medidas.botao, borda: Paleta.sobreLaranja, cor: Paleta.sobreLaranja))
        }
    }
}
