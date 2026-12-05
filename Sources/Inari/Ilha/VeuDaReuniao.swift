import InariNucleo
import SwiftUI

/// No modo reunião, no lugar da lista de avisos: diz por que e quantos estão escondidos (INA-F49).
struct VeuDaReuniao: View {
    let motivo: MotivoDaReuniao
    let avisos: Int
    let aoMostrar: () -> Void

    private var resumo: String {
        switch avisos {
        case 0: tr("Nada esperando", "Nothing waiting")
        case 1: tr("1 aviso escondido", "1 notice hidden")
        default: tr("\(avisos) avisos escondidos", "\(avisos) notices hidden")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("Modo reunião · \(motivo.texto)", "Meeting mode · \(motivo.texto)"))
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Paleta.texto)
                Text(resumo).font(.system(size: 12)).foregroundStyle(Paleta.secundario)
            }
            Button(tr("Mostrar", "Show"), action: aoMostrar)
                .buttonStyle(BotaoContorno(altura: 26))
        }
    }
}
