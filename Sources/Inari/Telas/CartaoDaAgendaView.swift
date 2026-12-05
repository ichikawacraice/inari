import InariNucleo
import SwiftUI

/// Cartão do resultado de um pedido agendado (INA-F57): fica em "Precisa de você" até o operador clicar "Ok".
/// Compacto: linha de 38 pt.
struct CartaoDaAgendaView: View {
    let aviso: AvisoDaAgenda
    let modo: ModoDaIlha
    /// Última mudança da lista sob o cursor; dentro da trava de 500 ms o clique é ignorado.
    let mudouEm: Date?
    let aoDispensar: () -> Void

    private var medidas: MedidasDaIlha { .de(modo) }
    private var titulo: String { aviso.enviado ? tr("Pedido agendado enviado", "Scheduled request sent") : tr("Pedido agendado não enviado", "Scheduled request not sent") }

    var body: some View {
        if modo == .compacto { linha } else { cartao }
    }

    private var cartao: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(titulo).font(.system(size: 13, weight: .bold)).foregroundStyle(Paleta.texto)
                Text(aviso.texto).font(.system(size: 12)).foregroundStyle(Paleta.secundario)
                    .fixedSize(horizontal: false, vertical: true)
            }
            botao
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 12))
    }

    private var linha: some View {
        HStack(spacing: 8) {
            Text(aviso.texto)
                .font(.system(size: 12)).foregroundStyle(Paleta.texto).lineLimit(1).truncationMode(.tail)
            Spacer(minLength: 8)
            botao
        }
        .padding(.horizontal, 10)
        .frame(height: medidas.linhaDeAviso)
        .frame(maxWidth: .infinity)
        .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 10))
    }

    private var botao: some View {
        Button(tr("Ok", "OK")) {
            guard aceitaClique(agora: Date(), ultimaMudanca: mudouEm) else { return }
            aoDispensar()
        }
        .buttonStyle(BotaoContorno(altura: medidas.botao))
    }
}
