import InariNucleo
import SwiftUI

/// Cartão "troca sugerida": a maior cota (5 h ou semana) da conta em uso passou do limite. "Trocar para Y" abre a
/// confirmação de sempre na aba Contas; sem conta com folga, o cartão só informa. Compacto: linha de 38 pt.
struct CartaoDeTrocaView: View {
    let sugestao: SugestaoDeTroca
    let modo: ModoDaIlha
    /// Última mudança da lista sob o cursor; dentro da trava de 500 ms o clique é ignorado.
    let mudouEm: Date?
    let aoTrocar: () -> Void
    let aoDispensar: () -> Void

    private var medidas: MedidasDaIlha { .de(modo) }

    var body: some View {
        if modo == .compacto { linha } else { cartao }
    }

    private var cartao: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(sugestao.titulo).font(.system(size: 13, weight: .bold)).foregroundStyle(Paleta.texto)
                Text(sugestao.texto).font(.system(size: 12)).foregroundStyle(Paleta.secundario)
                    .fixedSize(horizontal: false, vertical: true)
            }
            botoes
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 12))
    }

    private var linha: some View {
        HStack(spacing: 8) {
            Text(sugestao.texto)
                .font(.system(size: 12)).foregroundStyle(Paleta.texto).lineLimit(1).truncationMode(.tail)
                .help(sugestao.texto)
            Spacer(minLength: 8)
            botoes
        }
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
            if let nome = sugestao.nomeDestino {
                Button(tr("Trocar para \(nome)", "Switch to \(nome)")) { agir(aoTrocar) }
                    .buttonStyle(BotaoCheio(altura: medidas.botao))
            }
            Button(tr("Agora não", "Not now")) { agir(aoDispensar) }
                .buttonStyle(BotaoContorno(altura: medidas.botao))
        }
    }
}
