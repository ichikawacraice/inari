import InariNucleo
import SwiftUI

extension SecaoDeConfiguracao {
    static let ilha = SecaoDeConfiguracao(
        id: "ilha", titulo: tr("Ilha", "Island"), icone: "rectangle.topthird.inset.filled", ordem: 20
    ) { modelo in AnyView(SecaoIlhaView(modelo: modelo)) }
}

private struct SecaoIlhaView: View {
    @Bindable var modelo: ModeloDoApp

    var body: some View {
        Form {
            Section {
                Picker(tr("Tamanho", "Size"), selection: $modelo.ajustes.modo) {
                    Text(tr("Compacto", "Compact")).tag(ModoDaIlha.compacto)
                    Text(tr("Normal", "Normal")).tag(ModoDaIlha.normal)
                }
                .pickerStyle(.segmented)
                LabeledContent(tr("Tela", "Screen")) { SeletorDeTela(tela: $modelo.ajustes.tela) }
                Toggle(tr("Abrir sozinha com aviso", "Open by itself on a notice"), isOn: $modelo.ajustes.abrirSozinha)
                Toggle(tr("Fechar sozinha quando a lista esvazia", "Close by itself when the list empties"), isOn: $modelo.ajustes.fecharSozinha)
                Toggle(tr("Mostrar cota na barra", "Show quota in the bar"), isOn: $modelo.ajustes.mostrarCota)
                if LeitorDeReuniao.disponivel {
                    Toggle(tr("Discreta ao compartilhar a tela", "Discreet when sharing the screen"), isOn: $modelo.ajustes.reuniaoAutomatica)
                } else {
                    LabeledContent(tr("Discreta ao compartilhar a tela", "Discreet when sharing the screen"), value: tr("indisponível nesta versão do macOS", "unavailable on this macOS version"))
                }
                Toggle(tr("Mostrar a música tocando", "Show the music playing"), isOn: $modelo.ajustes.musica)
            }
        }
        .formStyle(.grouped)
    }
}
