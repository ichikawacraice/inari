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
                LabeledContent(tr("Tela", "Display")) { SeletorDeTela(tela: $modelo.ajustes.tela) }
                Toggle(tr("Abrir sozinha com aviso", "Open on its own for alerts"), isOn: $modelo.ajustes.abrirSozinha)
                Toggle(tr("Fechar sozinha quando a lista esvazia", "Close on its own when the list empties"), isOn: $modelo.ajustes.fecharSozinha)
                Toggle(tr("Fixar aberta (só o Recolher fecha)", "Keep open (only Collapse closes it)"), isOn: $modelo.ajustes.fixarAberta)
                Toggle(tr("Mostrar cota na barra", "Show quota in the bar"), isOn: $modelo.ajustes.mostrarCota)
                Toggle(tr("Mostrar CPU e memória com a ilha fechada", "Show CPU and memory with the island closed"), isOn: $modelo.ajustes.usoNaBarra)
                if LeitorDeReuniao.disponivel {
                    Toggle(tr("Discreta ao compartilhar a tela", "Low-key when sharing the screen"), isOn: $modelo.ajustes.reuniaoAutomatica)
                } else {
                    LabeledContent(tr("Discreta ao compartilhar a tela", "Low-key when sharing the screen"), value: tr("indisponível nesta versão do macOS", "not available on this macOS version"))
                }
                Toggle(tr("Mostrar a música tocando", "Show now playing"), isOn: $modelo.ajustes.musica)
                Toggle(tr("Raposinha solta na tela (arraste para onde quiser)", "Little fox loose on screen (drag it anywhere)"), isOn: $modelo.ajustes.raposinhaSolta)
            }
        }
        .formStyle(.grouped)
    }
}
