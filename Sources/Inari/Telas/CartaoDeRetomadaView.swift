import InariNucleo
import SwiftUI

/// Cartão "A cota voltou" (INA-F47): contagem com "Cancelar" e, depois dos envios, o resultado.
/// Compacto: linha de 38 pt.
struct CartaoDeRetomadaView: View {
    let contagem: ContagemDeRetomada?
    let resultado: String?
    let modo: ModoDaIlha
    /// Última mudança da lista sob o cursor; dentro da trava de 500 ms o clique é ignorado.
    let mudouEm: Date?
    let aoCancelar: () -> Void

    private var medidas: MedidasDaIlha { .de(modo) }

    var body: some View {
        if modo == .compacto { linha } else { cartao }
    }

    @ViewBuilder private var texto: some View {
        if let contagem {
            TimelineView(.periodic(from: .now, by: 1)) { contexto in
                Text(contagem.texto(agora: contexto.date))
            }
        } else if let resultado {
            Text(resultado)
        }
    }

    private var cartao: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("A cota voltou", "The quota is back")).font(.system(size: 13, weight: .bold)).foregroundStyle(Paleta.texto)
                texto.font(.system(size: 12)).foregroundStyle(Paleta.secundario)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if contagem != nil { botoes }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 12))
    }

    private var linha: some View {
        HStack(spacing: 8) {
            texto
                .font(.system(size: 12)).foregroundStyle(Paleta.texto).lineLimit(1).truncationMode(.tail)
            Spacer(minLength: 8)
            if contagem != nil { botoes }
        }
        .padding(.horizontal, 10)
        .frame(height: medidas.linhaDeAviso)
        .frame(maxWidth: .infinity)
        .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 10))
    }

    private var botoes: some View {
        Button(tr("Cancelar", "Cancel")) {
            guard aceitaClique(agora: Date(), ultimaMudanca: mudouEm) else { return }
            aoCancelar()
        }
        .buttonStyle(BotaoContorno(altura: medidas.botao))
    }
}
