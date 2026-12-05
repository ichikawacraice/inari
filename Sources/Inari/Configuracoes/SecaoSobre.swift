import InariNucleo
import SwiftUI

extension SecaoDeConfiguracao {
    static let sobre = SecaoDeConfiguracao(
        id: "sobre", titulo: tr("Sobre", "About"), icone: "info.circle", ordem: 90
    ) { _ in AnyView(SecaoSobreView()) }
}

private struct SecaoSobreView: View {
    var body: some View {
        Form {
            Section {
                LabeledContent("Inari", value: tr("versão \(Versao.atual)", "version \(Versao.atual)"))
                LabeledContent(tr("Gostou do Inari? Apoie o projeto", "Enjoying Inari? Support the project")) {
                    Button(tr("Ver como", "See how")) { SelecaoDeConfiguracao.compartilhada.secao = SecaoDeConfiguracao.apoie.id }
                }
            }
        }
        .formStyle(.grouped)
    }
}
