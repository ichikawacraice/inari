import InariNucleo
import SwiftUI

extension SecaoDeConfiguracao {
    static let ilha = SecaoDeConfiguracao(
        id: "ilha", titulo: "Ilha", icone: "rectangle.topthird.inset.filled", ordem: 20
    ) { modelo in AnyView(SecaoIlhaView(modelo: modelo)) }
}

private struct SecaoIlhaView: View {
    @Bindable var modelo: ModeloDoApp

    var body: some View {
        Form {
            Section {
                Picker("Tamanho", selection: $modelo.ajustes.modo) {
                    Text("Compacto").tag(ModoDaIlha.compacto)
                    Text("Normal").tag(ModoDaIlha.normal)
                }
                .pickerStyle(.segmented)
                LabeledContent("Tela") { SeletorDeTela(tela: $modelo.ajustes.tela) }
                Toggle("Abrir sozinha com aviso", isOn: $modelo.ajustes.abrirSozinha)
                Toggle("Fechar sozinha quando a lista esvazia", isOn: $modelo.ajustes.fecharSozinha)
                Toggle("Mostrar cota na barra", isOn: $modelo.ajustes.mostrarCota)
                if LeitorDeReuniao.disponivel {
                    Toggle("Discreta ao compartilhar a tela", isOn: $modelo.ajustes.reuniaoAutomatica)
                } else {
                    LabeledContent("Discreta ao compartilhar a tela", value: "indisponível nesta versão do macOS")
                }
                Toggle("Mostrar a música tocando", isOn: $modelo.ajustes.musica)
            }
        }
        .formStyle(.grouped)
    }
}
