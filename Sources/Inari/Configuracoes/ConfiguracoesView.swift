import Observation
import SwiftUI

/// Seção aberta na janela; `JanelaDeConfiguracoes.abrir(secao:)` muda daqui de fora.
@MainActor @Observable
final class SelecaoDeConfiguracao {
    /// A da janela: uma seção ou a ilha mudam daqui o que ela mostra.
    static let compartilhada = SelecaoDeConfiguracao()

    var secao: String = Catalogo.secoes.first?.id ?? "geral"
}

struct ConfiguracoesView: View {
    let modelo: ModeloDoApp
    @Bindable var selecao: SelecaoDeConfiguracao

    var body: some View {
        NavigationSplitView {
            List(Catalogo.secoes, selection: $selecao.secao) { secao in
                Label(secao.titulo, systemImage: secao.icone).tag(secao.id)
            }
            .navigationSplitViewColumnWidth(180)
        } detail: {
            if let secao = Catalogo.secoes.first(where: { $0.id == selecao.secao }) {
                secao.conteudo(modelo)
            }
        }
        .tint(Paleta.laranja)
    }
}
