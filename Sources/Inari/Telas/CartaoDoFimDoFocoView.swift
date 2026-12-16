import InariNucleo
import SwiftUI

/// "Foco encerrado: chegaram N avisos, M perguntas", no topo de "Precisa de você", onde os avisos seguidos esperam.
/// Com perguntas abertas na aba Perguntas, leva até lá.
struct CartaoDoFimDoFocoView: View {
    let resumo: ResumoDoFoco
    let modo: ModoDaIlha
    /// Última mudança da lista sob o cursor; dentro da trava de 500 ms o clique é ignorado.
    let mudouEm: Date?
    let aoVerPerguntas: (() -> Void)?
    let aoDispensar: () -> Void

    private var medidas: MedidasDaIlha { .de(modo) }

    var body: some View {
        HStack(spacing: 8) {
            Text(resumo.texto).font(.system(size: 13, weight: .semibold)).foregroundStyle(Paleta.texto)
                .lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
            if let aoVerPerguntas {
                Button(tr("Perguntas", "Questions")) { agir(aoVerPerguntas) }
                    .buttonStyle(BotaoCheio(altura: medidas.botao))
            }
            Button(tr("Ok", "OK")) { agir(aoDispensar) }
                .buttonStyle(BotaoContorno(altura: medidas.botao))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 12))
    }

    private func agir(_ acao: () -> Void) {
        guard aceitaClique(agora: Date(), ultimaMudanca: mudouEm) else { return }
        acao()
    }
}
